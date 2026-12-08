/*
 * Focused port of appnav/NotLoggedInFlowNode.kt and ConfirmAccountProviderNode.kt
 * from Element X Android v26.10.1 (PR #7865 & #7918).
 */
package io.element.android.features.login

import io.element.android.features.announcement.Announcement
import io.element.android.features.announcement.AnnouncementService
import io.element.android.libraries.matrix.api.FeatureFlagService
import io.element.android.libraries.matrix.api.FeatureFlags
import io.element.android.libraries.matrix.api.SessionData
import io.element.android.libraries.matrix.api.SessionStore

class NotLoggedInFlow(
    private val sessionStore: SessionStore,
    private val featureFlagService: FeatureFlagService,
    private val announcementService: AnnouncementService,
    private val onDone: () -> Unit,
) {
    fun onBuilt() {
        // Users entering the login flow while MultiAccount is enabled do not need the announcement (PR #7865)
        if (featureFlagService.isFeatureEnabled(FeatureFlags.MultiAccount)) {
            announcementService.onAnnouncementDismissed(Announcement.MultiAccount)
        }
    }

    fun onConfirmAccountProviderBackClick() {
        onDone()
    }

    fun completeLogin(sessionData: SessionData) {
        sessionStore.addSession(sessionData)
        onDone()
    }
}
