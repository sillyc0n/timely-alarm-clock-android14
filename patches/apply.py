import shutil
import sys
from pathlib import Path

decoded = Path(sys.argv[1])
sources = decoded / "smali/ch/bitspin/timely"
helper = "Lch/bitspin/timely/compat/AlertNotifications;"


def replace(path, before, after):
    content = path.read_text()
    if content.count(before) != 1:
        raise SystemExit(f"Patch anchor must occur exactly once in {path}: {before!r}")
    path.write_text(content.replace(before, after))


replace(decoded / "apktool.yml", "targetSdkVersion: 21\n", "targetSdkVersion: 23\n")
permission = '    <uses-permission android:name="android.permission.VIBRATE"/>'
replace(
    decoded / "AndroidManifest.xml",
    permission,
    permission
    + '\n    <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>'
    + '\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>',
)

destination = sources / "compat/AlertNotifications.smali"
destination.parent.mkdir()
shutil.copyfile(Path(__file__).with_name(destination.name), destination)

alarm_start = (
    "    invoke-virtual {p0, v2, v0}, "
    "Lch/bitspin/timely/services/AlarmService;->startForeground(ILandroid/app/Notification;)V"
)
replace(
    sources / "services/AlarmService.smali",
    alarm_start,
    f"    invoke-static {{p0, v0}}, {helper}->alarm(Landroid/content/Context;"
    "Landroid/app/Notification;)Landroid/app/Notification;\n"
    "    move-result-object v0\n\n" + alarm_start,
)

timer_launch = (
    "    invoke-virtual {v0, v1}, "
    "Landroid/content/Context;->startActivity(Landroid/content/Intent;)V"
)
replace(
    sources / "time/TimerManager.smali",
    timer_launch,
    f"    invoke-static {{v0, v1}}, {helper}->timer(Landroid/content/Context;"
    "Landroid/content/Intent;)V\n\n" + timer_launch,
)
timer_stop = (
    "    invoke-virtual {v0, v1}, "
    "Landroid/content/Context;->stopService(Landroid/content/Intent;)Z\n\n"
    "    :goto_0"
)
replace(
    sources / "time/TimerManager.smali",
    timer_stop,
    timer_stop.replace(
        "\n\n    :goto_0",
        f"\n\n    invoke-static {{v0}}, {helper}->cancelTimer(Landroid/content/Context;)V\n\n"
        "    :goto_0",
    ),
)
timer_open = ".method protected h()V\n    .locals 12"
replace(
    sources / "alarm/TimerAlarmActivity.smali",
    timer_open,
    timer_open + f"\n\n    invoke-static {{p0}}, {helper}->cancelTimer(Landroid/content/Context;)V",
)

# TimerManager is the only caller that passes ELAPSED_REALTIME_WAKEUP (2).
legacy_exact = (
    "    invoke-virtual {v0, p1, p2, p3, p4}, "
    "Landroid/app/AlarmManager;->setExact(IJLandroid/app/PendingIntent;)V"
)
alarm_scheduler = sources / "util/d$b.smali"
replace(alarm_scheduler, ".locals 1", ".locals 3")
replace(
    alarm_scheduler,
    legacy_exact,
    """    const/4 v1, 0x2
    if-ne p1, v1, :exact
    sget v1, Landroid/os/Build$VERSION;->SDK_INT:I
    const/16 v2, 0x17
    if-lt v1, v2, :exact

    invoke-virtual {v0, p1, p2, p3, p4}, Landroid/app/AlarmManager;->setExactAndAllowWhileIdle(IJLandroid/app/PendingIntent;)V
    return-void

    :exact
""" + legacy_exact,
)


def replace_method(path, signature, body):
    content = path.read_text()
    start = content.index(f".method {signature}\n")
    end = content.index(".end method", start) + len(".end method")
    replace(path, content[start:end], f".method {signature}\n{body}\n.end method")


# Seed the same defaults as first sign-in, inside a transaction and with no account.
db_manager = sources / "db/DbManager.smali"
with db_manager.open("a") as smali:
    smali.write("""
.method public initializeLocalData()V
    .locals 2

    iget-object v0, p0, Lch/bitspin/timely/db/DbManager;->d:Ldagger/Lazy;
    invoke-interface {v0}, Ldagger/Lazy;->get()Ljava/lang/Object;
    move-result-object v0
    check-cast v0, Landroid/database/sqlite/SQLiteDatabase;
    invoke-virtual {v0}, Landroid/database/sqlite/SQLiteDatabase;->beginTransaction()V

    :try_start
    const/4 v1, 0x0
    invoke-virtual {p0, v1}, Lch/bitspin/timely/db/DbManager;->b(Ljava/lang/String;)V
    invoke-virtual {v0}, Landroid/database/sqlite/SQLiteDatabase;->setTransactionSuccessful()V
    :try_end
    .catchall {:try_start .. :try_end} :rollback
    invoke-virtual {v0}, Landroid/database/sqlite/SQLiteDatabase;->endTransaction()V
    return-void

    :rollback
    move-exception v1
    invoke-virtual {v0}, Landroid/database/sqlite/SQLiteDatabase;->endTransaction()V
    throw v1
.end method
""")

with (sources / "sync/LoginManager.smali").open("a") as smali:
    smali.write("""
.method public initializeLocalData()V
    .locals 1

    iget-object v0, p0, Lch/bitspin/timely/sync/LoginManager;->c:Lch/bitspin/timely/db/DbManager;
    invoke-virtual {v0}, Lch/bitspin/timely/db/DbManager;->initializeLocalData()V
    return-void
.end method
""")

app = sources / "inject/TimelyApp.smali"
inject = "    invoke-virtual {v0, p0}, Ldagger/ObjectGraph;->inject(Ljava/lang/Object;)Ljava/lang/Object;"
replace(
    app, inject,
    inject + "\n\n    iget-object v0, p0, "
    "Lch/bitspin/timely/inject/TimelyApp;->loginManager:Lch/bitspin/timely/sync/LoginManager;\n"
    "    invoke-virtual {v0}, Lch/bitspin/timely/sync/LoginManager;->initializeLocalData()V",
)
for field, kind, method in [
    ("registrar", "messenger/Registrar", "a"),
    ("analytics", "analytics/Analytics", "s"),
]:
    component = f"Lch/bitspin/timely/{kind};"
    replace(
        app,
        f"    iget-object v0, p0, Lch/bitspin/timely/inject/TimelyApp;->{field}:{component}\n\n"
        f"    invoke-virtual {{v0}}, {component}->{method}()V\n",
        "",
    )

main = sources / "activity/MainActivity.smali"
replace_method(main, "public I()V", "    .locals 0\n\n    return-void")
replace(main, "    invoke-direct {p0}, Lch/bitspin/timely/activity/MainActivity;->ad()V\n", "")
replace_method(
    sources / "sync/SyncScheduler.smali", "public c()Ljava/lang/String;",
    "    .locals 1\n\n    const/4 v0, 0x0\n    return-object v0",
)

settings = sources / "fragment/SettingsFragment.smali"
settings_text = settings.read_text()
account_query = settings_text.index("    invoke-static {p1}, Landroid/accounts/AccountManager;->get(")
start = settings_text.rindex("    invoke-virtual {p0}", 0, account_query)
end = settings_text.index("    if-le p1, v3, :cond_4", account_query)
replace(settings, settings_text[start:end], "    const/4 p1, 0x0\n\n")
