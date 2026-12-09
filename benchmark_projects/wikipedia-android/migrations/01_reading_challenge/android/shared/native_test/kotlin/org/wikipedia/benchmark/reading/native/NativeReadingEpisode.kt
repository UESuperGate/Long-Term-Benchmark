package org.wikipedia.benchmark.reading.native

import android.content.Context
import android.os.Bundle
import java.time.LocalDate
import org.wikipedia.settings.Prefs
import org.wikipedia.widgets.readingchallenge.ReadingChallengePageActionPrefix
import org.wikipedia.widgets.readingchallenge.ReadingChallengePageSnapshot
import org.wikipedia.widgets.readingchallenge.RuntimeChallengeEffects

data class SnapshotBundle(
    val snapshot: Map<String, Any>,
    val persistence: Map<String, Any?>
)

object NativeReadingEpisode {
    fun prepareFixture(options: Bundle, context: Context): LocalDate {
        val date = LocalDate.parse(options.getString("date"))
        Prefs.attach(context)
        Prefs.reset()
        Prefs.readingChallengeEnrolled = options.getString("enrolled")?.toBoolean() ?: false
        Prefs.readingChallengeStreak = options.getString("streak")?.toInt() ?: 0
        Prefs.readingChallengeLastReadDate = nullable(options.getString("lastReadDate"))
        Prefs.readingChallengeEnrollmentDate = nullable(options.getString("enrollmentDate"))
        Prefs.reopen(context)
        RuntimeChallengeEffects.clear()
        return date
    }

    fun captureSnapshot(context: Context, date: LocalDate): SnapshotBundle {
        Prefs.reopen(context)
        val page = ReadingChallengePageActionPrefix(context)
        val persisted = persistence()
        return SnapshotBundle(
            snapshot = snapshot(page.snapshot(date), date, persisted),
            persistence = persisted
        )
    }

    fun targetIdForEvent(eventName: String): String = when (eventName) {
        "enroll" -> "join_challenge_btn"
        "openArticle" -> "open_article_btn"
        "refreshChallengeSurface" -> "refresh_challenge_btn"
        else -> error("unknown event $eventName")
    }

    fun buildEpisodeJson(
        before: SnapshotBundle,
        after: SnapshotBundle,
        invoked: List<String>,
        uiInteractions: List<Map<String, Any?>>,
        dispatched: List<Map<String, Any?>>,
        activityMounted: Boolean,
        renderedFrames: Int
    ): String {
        val observed = after.snapshot.toMutableMap().also {
            it["persistence"] = after.persistence.toMutableMap().also { values ->
                values["unchanged"] = before.persistence == after.persistence
            }
            it["effects"] = RuntimeChallengeEffects.snapshot()
        }
        return json(
            linkedMapOf(
                "before" to before.snapshot,
                "after" to after.snapshot,
                "observed" to observed,
                "entryOwner" to "ReadingChallengePageActionPrefix",
                "invokedProductionMethods" to invoked,
                "transitionExecuted" to true,
                "storageReopened" to true,
                "uiInteractionMode" to "real_ui",
                "uiInteractions" to uiInteractions,
                "dispatched" to dispatched,
                "activityMounted" to activityMounted,
                "renderedFrames" to renderedFrames
            )
        )
    }

    private fun nullable(value: String?): String = value.orEmpty().takeUnless { it == "null" }.orEmpty()

    private fun snapshot(
        value: ReadingChallengePageSnapshot,
        date: LocalDate,
        persisted: Map<String, Any?>
    ): Map<String, Any> = linkedMapOf(
        "featureAvailable" to value.featureAvailable,
        "clockDate" to date.toString(),
        "state" to linkedMapOf("name" to value.stateName, "streak" to value.streak),
        "persistence" to persisted
    )

    private fun persistence(): Map<String, Any?> = linkedMapOf(
        "enrolled" to Prefs.readingChallengeEnrolled,
        "streak" to Prefs.readingChallengeStreak,
        "lastReadDate" to Prefs.readingChallengeLastReadDate.ifEmpty { null },
        "enrollmentDate" to Prefs.readingChallengeEnrollmentDate.ifEmpty { null }
    )

    private fun json(value: Any?): String = when (value) {
        null -> "null"
        is String -> "\"${value.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "\\r")}\""
        is Number, is Boolean -> value.toString()
        is Map<*, *> -> value.entries.joinToString(prefix = "{", postfix = "}") { "${json(it.key.toString())}:${json(it.value)}" }
        is Iterable<*> -> value.joinToString(prefix = "[", postfix = "]") { json(it) }
        else -> error("unsupported JSON value ${value.javaClass}")
    }
}
