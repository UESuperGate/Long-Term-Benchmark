/*
 * Focused port of DefaultMatrixToConverter.kt and DefaultPermalinkParser.kt.
 */
package io.element.android.libraries.matrix.impl.permalink

import io.element.android.libraries.matrix.api.EventId
import io.element.android.libraries.matrix.api.RoomAlias
import io.element.android.libraries.matrix.api.RoomId
import io.element.android.libraries.matrix.api.RoomIdOrAlias
import io.element.android.libraries.matrix.api.ThreadId
import io.element.android.libraries.matrix.api.UserId
import io.element.android.libraries.matrix.api.PermalinkData
import io.element.android.libraries.matrix.api.PermalinkParser
import java.net.URLDecoder

class DefaultMatrixToConverter {
    fun convert(uriString: String): String? {
        val normalized = if (uriString.startsWith(MATRIX_TO_CUSTOM_SCHEME_BASE_URL)) {
            "https://app.element.io/#/" + uriString.removePrefix(MATRIX_TO_CUSTOM_SCHEME_BASE_URL)
        } else {
            uriString
        }
        if (normalized.startsWith(MATRIX_TO_BASE_URL)) {
            return normalized
        }
        for (path in SUPPORTED_PATHS) {
            if (path in normalized) {
                return MATRIX_TO_BASE_URL + normalized.substringAfter(path)
            }
        }
        return null
    }

    companion object {
        private const val MATRIX_TO_BASE_URL = "https://matrix.to/#/"
        private const val MATRIX_TO_CUSTOM_SCHEME_BASE_URL = "element://"
        private val SUPPORTED_PATHS = listOf("/#/room/", "/#/user/", "/#/group/")
    }
}

class DefaultPermalinkParser(
    private val converter: DefaultMatrixToConverter = DefaultMatrixToConverter(),
) : PermalinkParser {
    override fun parse(uriString: String): PermalinkData {
        if (uriString.startsWith("matrix:")) {
            return parseMatrixScheme(uriString)
        }
        val matrixTo = converter.convert(uriString) ?: return PermalinkData.FallbackLink(uriString)
        val fragmentIndex = matrixTo.indexOf('#')
        if (fragmentIndex < 0) return PermalinkData.FallbackLink(uriString)
        val fragment = matrixTo.substring(fragmentIndex + 1).removePrefix("/")
        if (fragment.isEmpty()) return PermalinkData.FallbackLink(uriString)

        val qIndex = fragment.indexOf('?')
        val pathRaw = if (qIndex >= 0) fragment.substring(0, qIndex) else fragment
        val queryRaw = if (qIndex >= 0) fragment.substring(qIndex + 1) else ""
        val params = parseQuery(queryRaw)
        val viaParameters = params["via"].orEmpty()

        val decodedPath = decode(pathRaw)
        if (decodedPath.startsWith("@") && isValidUserId(decodedPath)) {
            return PermalinkData.UserLink(UserId(decodedPath))
        }

        val segments = pathRaw.split('/').filter { it.isNotEmpty() }.map(::decode)
        if (segments.isEmpty()) return PermalinkData.FallbackLink(uriString)

        val head = segments[0]
        if (head.startsWith("@") && segments.size == 1 && isValidUserId(head)) {
            return PermalinkData.UserLink(UserId(head))
        }

        val email = params["email"]?.firstOrNull()
        val signUrl = params["signurl"]?.firstOrNull()
        val token = params["token"]?.firstOrNull()
        if (head.startsWith("!") && isValidRoomOrAlias(head, '!') && email != null && signUrl != null && token != null) {
            return PermalinkData.RoomEmailInviteLink(
                roomId = RoomId(head),
                email = email,
                signUrl = signUrl,
                token = token,
            )
        }

        val roomIdOrAlias: RoomIdOrAlias? = when {
            isValidRoomOrAlias(head, '!') -> RoomIdOrAlias.Id(RoomId(head))
            isValidRoomOrAlias(head, '#') -> RoomIdOrAlias.Alias(RoomAlias(head))
            else -> null
        }
        if (roomIdOrAlias == null) return PermalinkData.FallbackLink(uriString)

        return when (segments.size) {
            1 -> PermalinkData.RoomLink(roomIdOrAlias = roomIdOrAlias, viaParameters = viaParameters)
            2 -> {
                val ev = segments[1]
                if (!isValidEventId(ev)) return PermalinkData.FallbackLink(uriString)
                PermalinkData.RoomLink(
                    roomIdOrAlias = roomIdOrAlias,
                    eventId = EventId(ev),
                    viaParameters = viaParameters,
                )
            }
            3 -> {
                val th = segments[1]
                val ev = segments[2]
                if (!isValidEventId(th) || !isValidEventId(ev)) return PermalinkData.FallbackLink(uriString)
                PermalinkData.RoomLink(
                    roomIdOrAlias = roomIdOrAlias,
                    eventId = EventId(ev),
                    threadId = ThreadId(th),
                    viaParameters = viaParameters,
                )
            }
            else -> PermalinkData.FallbackLink(uriString)
        }
    }

    private fun parseMatrixScheme(uriString: String): PermalinkData {
        val body = uriString.removePrefix("matrix:")
        val qIndex = body.indexOf('?')
        val pathRaw = if (qIndex >= 0) body.substring(0, qIndex) else body
        val queryRaw = if (qIndex >= 0) body.substring(qIndex + 1) else ""
        val via = parseQuery(queryRaw)["via"].orEmpty()
        val parts = pathRaw.split('/').filter { it.isNotEmpty() }.map(::decode)
        if (parts.size < 2) return PermalinkData.FallbackLink(uriString)
        return when (parts[0]) {
            "u" -> {
                val uid = "@" + parts[1]
                if (isValidUserId(uid)) PermalinkData.UserLink(UserId(uid)) else PermalinkData.FallbackLink(uriString)
            }
            "r" -> {
                val alias = "#" + parts[1]
                if (isValidRoomOrAlias(alias, '#')) {
                    PermalinkData.RoomLink(RoomIdOrAlias.Alias(RoomAlias(alias)), viaParameters = via)
                } else {
                    PermalinkData.FallbackLink(uriString)
                }
            }
            "roomid" -> {
                val rid = "!" + parts[1]
                if (isValidRoomOrAlias(rid, '!')) {
                    PermalinkData.RoomLink(RoomIdOrAlias.Id(RoomId(rid)), viaParameters = via)
                } else {
                    PermalinkData.FallbackLink(uriString)
                }
            }
            else -> PermalinkData.FallbackLink(uriString)
        }
    }

    private fun parseQuery(query: String): Map<String, List<String>> {
        if (query.isEmpty()) return emptyMap()
        val result = linkedMapOf<String, MutableList<String>>()
        for (pair in query.split('&')) {
            if (pair.isEmpty()) continue
            val eq = pair.indexOf('=')
            val k = decode(if (eq >= 0) pair.substring(0, eq) else pair)
            val v = decode(if (eq >= 0) pair.substring(eq + 1) else "")
            result.getOrPut(k) { mutableListOf() }.add(v)
        }
        return result
    }

    private fun decode(s: String): String =
        runCatching { URLDecoder.decode(s, "UTF-8") }.getOrDefault(s)

    private fun isValidUserId(value: String): Boolean {
        val colon = value.indexOf(':')
        return value.startsWith("@") && colon > 1 && colon < value.length - 1
    }

    private fun isValidRoomOrAlias(value: String, sigil: Char): Boolean {
        val colon = value.indexOf(':')
        return value.startsWith(sigil) && colon > 1 && colon < value.length - 1
    }

    private fun isValidEventId(value: String): Boolean = value.startsWith("$") && value.length > 1
}
