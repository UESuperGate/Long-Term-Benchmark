/*
 * Focused port of features/announcement/{api,impl} (Element X Android v26.10.1, PR #7865 & #7904).
 */
package io.element.android.features.announcement

import io.element.android.libraries.matrix.api.AnnouncementPreferencesStore

enum class AnnouncementStatus {
    NeverShown,
    Show,
    Shown,
}

sealed interface Announcement {
    val wireName: String

    enum class Fullscreen(override val wireName: String) : Announcement {
        Space("Space"),
    }

    data object NewNotificationSound : Announcement {
        override val wireName: String = "NewNotificationSound"
    }

    data object MultiAccount : Announcement {
        override val wireName: String = "MultiAccount"
    }

    data object SwipeAvatarToSwitchAccount : Announcement {
        override val wireName: String = "SwipeAvatarToSwitchAccount"
    }
}

interface AnnouncementStore {
    fun getAnnouncementStatus(announcement: Announcement): AnnouncementStatus
    fun setAnnouncementStatus(announcement: Announcement, status: AnnouncementStatus)
    fun reset()
    fun addListener(listener: () -> Unit)
}

interface AnnouncementService {
    fun showAnnouncement(announcement: Announcement)
    fun onAnnouncementDismissed(announcement: Announcement)
    fun announcementsToShow(): List<Announcement>
    fun statusOf(announcement: Announcement): AnnouncementStatus
    fun allStatuses(): Map<String, AnnouncementStatus>
    fun addListener(listener: () -> Unit)
}

private const val SPACE_ANNOUNCEMENT_KEY = "Space"
private const val NEW_NOTIFICATION_SOUND_KEY = "NewNotificationSound"
private const val MULTI_ACCOUNT_KEY = "MultiAccount"
private const val SWIPE_AVATAR_TO_SWITCH_ACCOUNT_KEY = "SwipeAvatarToSwitchAccount"

class DefaultAnnouncementStore(
    private val prefs: AnnouncementPreferencesStore,
) : AnnouncementStore {
    override fun getAnnouncementStatus(announcement: Announcement): AnnouncementStatus {
        val defaultStatus = when (announcement) {
            Announcement.Fullscreen.Space -> AnnouncementStatus.Shown
            Announcement.NewNotificationSound -> AnnouncementStatus.Shown
            Announcement.MultiAccount -> AnnouncementStatus.NeverShown
            Announcement.SwipeAvatarToSwitchAccount -> AnnouncementStatus.NeverShown
        }
        val ordinal = prefs.getStatusOrdinal(announcement.toKey()) ?: return defaultStatus
        return AnnouncementStatus.entries.getOrElse(ordinal) { defaultStatus }
    }

    override fun setAnnouncementStatus(announcement: Announcement, status: AnnouncementStatus) {
        prefs.setStatusOrdinal(announcement.toKey(), status.ordinal)
    }

    override fun reset() {
        prefs.clear()
    }

    override fun addListener(listener: () -> Unit) {
        prefs.addListener(listener)
    }

    private fun Announcement.toKey(): String = when (this) {
        Announcement.Fullscreen.Space -> SPACE_ANNOUNCEMENT_KEY
        Announcement.NewNotificationSound -> NEW_NOTIFICATION_SOUND_KEY
        Announcement.MultiAccount -> MULTI_ACCOUNT_KEY
        Announcement.SwipeAvatarToSwitchAccount -> SWIPE_AVATAR_TO_SWITCH_ACCOUNT_KEY
    }
}

class DefaultAnnouncementService(
    private val announcementStore: AnnouncementStore,
) : AnnouncementService {
    override fun showAnnouncement(announcement: Announcement) {
        when (announcement) {
            is Announcement.Fullscreen -> showAnnouncementIfNeverShown(announcement)
            Announcement.NewNotificationSound -> {
                announcementStore.setAnnouncementStatus(Announcement.NewNotificationSound, AnnouncementStatus.Show)
            }
            Announcement.MultiAccount -> showAnnouncementIfNeverShown(announcement)
            Announcement.SwipeAvatarToSwitchAccount -> showAnnouncementIfNeverShown(announcement)
        }
    }

    override fun onAnnouncementDismissed(announcement: Announcement) {
        announcementStore.setAnnouncementStatus(announcement, AnnouncementStatus.Shown)
    }

    override fun announcementsToShow(): List<Announcement> = buildList {
        if (announcementStore.getAnnouncementStatus(Announcement.NewNotificationSound) == AnnouncementStatus.Show) {
            add(Announcement.NewNotificationSound)
        }
        if (announcementStore.getAnnouncementStatus(Announcement.MultiAccount) != AnnouncementStatus.Shown) {
            add(Announcement.MultiAccount)
        }
        if (announcementStore.getAnnouncementStatus(Announcement.SwipeAvatarToSwitchAccount) != AnnouncementStatus.Shown) {
            add(Announcement.SwipeAvatarToSwitchAccount)
        }
    }

    override fun statusOf(announcement: Announcement): AnnouncementStatus =
        announcementStore.getAnnouncementStatus(announcement)

    override fun allStatuses(): Map<String, AnnouncementStatus> = linkedMapOf(
        Announcement.Fullscreen.Space.wireName to getStatus(Announcement.Fullscreen.Space),
        Announcement.NewNotificationSound.wireName to getStatus(Announcement.NewNotificationSound),
        Announcement.MultiAccount.wireName to getStatus(Announcement.MultiAccount),
        Announcement.SwipeAvatarToSwitchAccount.wireName to getStatus(Announcement.SwipeAvatarToSwitchAccount),
    )

    private fun getStatus(announcement: Announcement): AnnouncementStatus =
        announcementStore.getAnnouncementStatus(announcement)

    override fun addListener(listener: () -> Unit) {
        announcementStore.addListener(listener)
    }

    private fun showAnnouncementIfNeverShown(announcement: Announcement) {
        val currentValue = announcementStore.getAnnouncementStatus(announcement)
        if (currentValue == AnnouncementStatus.NeverShown) {
            announcementStore.setAnnouncementStatus(announcement, AnnouncementStatus.Show)
        }
    }
}
