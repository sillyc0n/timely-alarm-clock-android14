.class public final Lch/bitspin/timely/compat/AlertNotifications;
.super Ljava/lang/Object;

.method private static manager(Landroid/content/Context;)Landroid/app/NotificationManager;
    .locals 1

    const-string v0, "notification"
    invoke-virtual {p0, v0}, Landroid/content/Context;->getSystemService(Ljava/lang/String;)Ljava/lang/Object;
    move-result-object v0
    check-cast v0, Landroid/app/NotificationManager;
    return-object v0
.end method

.method private static canPostAlerts(Landroid/content/Context;)Z
    .locals 2

    sget v0, Landroid/os/Build$VERSION;->SDK_INT:I
    const/16 v1, 0x1d
    if-lt v0, v1, :unsupported

    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->manager(Landroid/content/Context;)Landroid/app/NotificationManager;
    move-result-object v0
    invoke-virtual {v0}, Landroid/app/NotificationManager;->areNotificationsEnabled()Z
    move-result v0
    return v0

    :unsupported
    const/4 v0, 0x0
    return v0
.end method

.method private static prepare(Landroid/content/Context;)V
    .locals 4

    # AlarmService already plays the alarm sound.
    const-string v0, "timely_alerts"
    new-instance v1, Landroid/app/NotificationChannel;
    const-string v2, "Timely alarms"
    const/4 v3, 0x4
    invoke-direct {v1, v0, v2, v3}, Landroid/app/NotificationChannel;-><init>(Ljava/lang/String;Ljava/lang/CharSequence;I)V
    const/4 v2, 0x0
    invoke-virtual {v1, v2, v2}, Landroid/app/NotificationChannel;->setSound(Landroid/net/Uri;Landroid/media/AudioAttributes;)V
    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->manager(Landroid/content/Context;)Landroid/app/NotificationManager;
    move-result-object v2
    invoke-virtual {v2, v1}, Landroid/app/NotificationManager;->createNotificationChannel(Landroid/app/NotificationChannel;)V

    # Keep the channel's default sound for timer alerts shown as a notification.
    const-string v0, "timely_timer"
    new-instance v1, Landroid/app/NotificationChannel;
    const-string v3, "Timely timer"
    const/4 v2, 0x4
    invoke-direct {v1, v0, v3, v2}, Landroid/app/NotificationChannel;-><init>(Ljava/lang/String;Ljava/lang/CharSequence;I)V
    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->manager(Landroid/content/Context;)Landroid/app/NotificationManager;
    move-result-object v2
    invoke-virtual {v2, v1}, Landroid/app/NotificationManager;->createNotificationChannel(Landroid/app/NotificationChannel;)V

    return-void
.end method

.method public static alarm(Landroid/content/Context;Landroid/app/Notification;)Landroid/app/Notification;
    .locals 5

    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->canPostAlerts(Landroid/content/Context;)Z
    move-result v0
    if-eqz v0, :legacy

    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->prepare(Landroid/content/Context;)V
    const-string v0, "timely_alerts"
    invoke-static {p0, p1}, Landroid/app/Notification$Builder;->recoverBuilder(Landroid/content/Context;Landroid/app/Notification;)Landroid/app/Notification$Builder;
    move-result-object v1
    invoke-virtual {v1, v0}, Landroid/app/Notification$Builder;->setChannelId(Ljava/lang/String;)Landroid/app/Notification$Builder;
    const-string v2, "alarm"
    invoke-virtual {v1, v2}, Landroid/app/Notification$Builder;->setCategory(Ljava/lang/String;)Landroid/app/Notification$Builder;
    iget-object v4, p1, Landroid/app/Notification;->contentIntent:Landroid/app/PendingIntent;
    const/4 v3, 0x1
    invoke-virtual {v1, v4, v3}, Landroid/app/Notification$Builder;->setFullScreenIntent(Landroid/app/PendingIntent;Z)Landroid/app/Notification$Builder;
    invoke-virtual {v1}, Landroid/app/Notification$Builder;->build()Landroid/app/Notification;
    move-result-object p1

    :legacy
    return-object p1
.end method

.method public static timer(Landroid/content/Context;Landroid/content/Intent;)V
    .locals 4

    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->canPostAlerts(Landroid/content/Context;)Z
    move-result v0
    if-eqz v0, :done

    const/4 v0, 0x0
    const v1, 0xc000000
    invoke-static {p0, v0, p1, v1}, Landroid/app/PendingIntent;->getActivity(Landroid/content/Context;ILandroid/content/Intent;I)Landroid/app/PendingIntent;
    move-result-object v0
    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->prepare(Landroid/content/Context;)V
    new-instance v1, Landroid/app/Notification$Builder;
    const-string v2, "timely_timer"
    invoke-direct {v1, p0, v2}, Landroid/app/Notification$Builder;-><init>(Landroid/content/Context;Ljava/lang/String;)V
    const-string v2, "alarm"
    invoke-virtual {v1, v2}, Landroid/app/Notification$Builder;->setCategory(Ljava/lang/String;)Landroid/app/Notification$Builder;
    invoke-virtual {p0}, Landroid/content/Context;->getApplicationInfo()Landroid/content/pm/ApplicationInfo;
    move-result-object v2
    iget v3, v2, Landroid/content/pm/ApplicationInfo;->icon:I
    invoke-virtual {v1, v3}, Landroid/app/Notification$Builder;->setSmallIcon(I)Landroid/app/Notification$Builder;
    invoke-virtual {p0}, Landroid/content/Context;->getPackageManager()Landroid/content/pm/PackageManager;
    move-result-object v3
    invoke-virtual {v2, v3}, Landroid/content/pm/ApplicationInfo;->loadLabel(Landroid/content/pm/PackageManager;)Ljava/lang/CharSequence;
    move-result-object v2
    invoke-virtual {v1, v2}, Landroid/app/Notification$Builder;->setContentTitle(Ljava/lang/CharSequence;)Landroid/app/Notification$Builder;
    const-string v2, "Timer finished"
    invoke-virtual {v1, v2}, Landroid/app/Notification$Builder;->setContentText(Ljava/lang/CharSequence;)Landroid/app/Notification$Builder;
    invoke-virtual {v1, v0}, Landroid/app/Notification$Builder;->setContentIntent(Landroid/app/PendingIntent;)Landroid/app/Notification$Builder;
    const/4 v2, 0x1
    invoke-virtual {v1, v0, v2}, Landroid/app/Notification$Builder;->setFullScreenIntent(Landroid/app/PendingIntent;Z)Landroid/app/Notification$Builder;
    invoke-virtual {v1, v2}, Landroid/app/Notification$Builder;->setAutoCancel(Z)Landroid/app/Notification$Builder;
    invoke-virtual {v1}, Landroid/app/Notification$Builder;->build()Landroid/app/Notification;
    move-result-object v0
    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->manager(Landroid/content/Context;)Landroid/app/NotificationManager;
    move-result-object v1
    const/4 v2, 0x4
    invoke-virtual {v1, v2, v0}, Landroid/app/NotificationManager;->notify(ILandroid/app/Notification;)V

    :done
    return-void
.end method

.method public static cancelTimer(Landroid/content/Context;)V
    .locals 2

    invoke-static {p0}, Lch/bitspin/timely/compat/AlertNotifications;->manager(Landroid/content/Context;)Landroid/app/NotificationManager;
    move-result-object v0
    const/4 v1, 0x4
    invoke-virtual {v0, v1}, Landroid/app/NotificationManager;->cancel(I)V
    return-void
.end method
