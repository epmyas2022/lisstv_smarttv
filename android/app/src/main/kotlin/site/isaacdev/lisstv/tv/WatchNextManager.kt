package site.isaacdev.lisstv.tv

import android.content.ContentUris
import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import androidx.tvprovider.media.tv.Channel
import androidx.tvprovider.media.tv.ChannelLogoUtils
import androidx.tvprovider.media.tv.PreviewProgram
import androidx.tvprovider.media.tv.TvContractCompat
import androidx.tvprovider.media.tv.WatchNextProgram

class WatchNextManager(private val context: Context) {

    companion object {
        private const val TAG = "LissTvWatchNext"
        private const val CHANNEL_INTERNAL_ID = "lisstv_continue_watching"
        private val PROJECTION = arrayOf(
            TvContractCompat.WatchNextPrograms._ID,
            TvContractCompat.WatchNextPrograms.COLUMN_INTERNAL_PROVIDER_ID,
        )
        private val CHANNEL_PROJECTION = arrayOf(
            TvContractCompat.Channels._ID,
            TvContractCompat.Channels.COLUMN_INTERNAL_PROVIDER_ID,
        )
    }

    fun upsert(
        data: Map<String, Any?>,
        engagementTimeMs: Long = System.currentTimeMillis(),
        existingRowId: Long? = null,
        lookupExisting: Boolean = true,
    ) {
        val internalId = (data["internalId"] as? String)?.trim().orEmpty()
        val title = (data["title"] as? String)?.trim().orEmpty()
        val intentUriStr = (data["intentUri"] as? String)?.trim().orEmpty()
        if (internalId.isEmpty() || title.isEmpty() || intentUriStr.isEmpty()) return

        val description = (data["description"] as? String).orEmpty()
        val posterArtUri = (data["posterArtUri"] as? String).orEmpty()
        val isSerie = data["isSerie"] as? Boolean ?: false
        val kind = data["kind"] as? String ?: "continue"
        val positionMs = (data["positionMs"] as? Number)?.toInt() ?: 0
        val durationMs = (data["durationMs"] as? Number)?.toInt() ?: 0

        val builder = WatchNextProgram.Builder()
            .setType(
                if (isSerie) TvContractCompat.WatchNextPrograms.TYPE_TV_EPISODE
                else TvContractCompat.WatchNextPrograms.TYPE_MOVIE
            )
            .setWatchNextType(
                if (kind == "next") TvContractCompat.WatchNextPrograms.WATCH_NEXT_TYPE_NEXT
                else TvContractCompat.WatchNextPrograms.WATCH_NEXT_TYPE_CONTINUE
            )
            .setTitle(title)
            .setDescription(description)
            .setInternalProviderId(internalId)
            .setIntentUri(Uri.parse(intentUriStr))
            .setPosterArtAspectRatio(TvContractCompat.WatchNextPrograms.ASPECT_RATIO_16_9)
            .setLastEngagementTimeUtcMillis(engagementTimeMs)

        if (posterArtUri.isNotEmpty()) {
            builder.setPosterArtUri(Uri.parse(posterArtUri))
        }
        if (durationMs > 0) {
            builder.setDurationMillis(durationMs)
        }
        builder.setLastPlaybackPositionMillis(if (positionMs > 0) positionMs else 0)

        val values = builder.build().toContentValues()
        try {
            val resolvedId = existingRowId ?: if (lookupExisting) findProgramId(internalId) else null
            if (resolvedId != null) {
                val uri = TvContractCompat.buildWatchNextProgramUri(resolvedId)
                context.contentResolver.update(uri, values, null, null)
            } else {
                context.contentResolver.insert(
                    TvContractCompat.WatchNextPrograms.CONTENT_URI,
                    values,
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "Unable to upsert Watch Next program: ${e.message}")
        }
    }

    fun remove(internalId: String) {
        val cleanId = internalId.trim()
        if (cleanId.isEmpty()) return
        try {
            val existingId = findProgramId(cleanId) ?: return
            val uri = TvContractCompat.buildWatchNextProgramUri(existingId)
            context.contentResolver.delete(uri, null, null)
        } catch (e: Exception) {
            Log.w(TAG, "Unable to remove Watch Next program: ${e.message}")
        }
    }

    fun syncList(programs: List<Map<String, Any?>>) {
        val desiredIds = programs
            .mapNotNull { (it["internalId"] as? String)?.trim() }
            .filter { it.isNotEmpty() }
            .toSet()

        try {
            val existing = listExistingPrograms()
            for ((existingInternalId, rowId) in existing) {
                if (!desiredIds.contains(existingInternalId)) {
                    val uri = TvContractCompat.buildWatchNextProgramUri(rowId)
                    context.contentResolver.delete(uri, null, null)
                }
            }
            // programs arrives most-recent-first; assign descending timestamps so index 0 stays first.
            val baseTime = System.currentTimeMillis()
            programs.forEachIndexed { index, program ->
                val internalId = (program["internalId"] as? String)?.trim().orEmpty()
                upsert(
                    data = program,
                    engagementTimeMs = baseTime - (index * 1000L),
                    existingRowId = existing[internalId],
                    lookupExisting = false,
                )
            }
            syncPreviewChannel(programs)
        } catch (e: Exception) {
            Log.w(TAG, "Unable to sync Watch Next list: ${e.message}")
        }
    }

    private fun getOrCreateDefaultChannelId(): Long? {
        context.contentResolver.query(
            TvContractCompat.Channels.CONTENT_URI,
            CHANNEL_PROJECTION,
            null,
            null,
            null,
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(TvContractCompat.Channels._ID)
            val provIdx = cursor.getColumnIndex(
                TvContractCompat.Channels.COLUMN_INTERNAL_PROVIDER_ID,
            )
            while (cursor.moveToNext()) {
                if (idIdx >= 0 && provIdx >= 0 &&
                    cursor.getString(provIdx) == CHANNEL_INTERNAL_ID
                ) {
                    return cursor.getLong(idIdx)
                }
            }
        }

        val channel = Channel.Builder()
            .setType(TvContractCompat.Channels.TYPE_PREVIEW)
            .setDisplayName("Liss TV • Continuar viendo")
            .setInternalProviderId(CHANNEL_INTERNAL_ID)
            .setAppLinkIntentUri(Uri.parse("lisstv://home"))
            .build()

        val uri = context.contentResolver.insert(
            TvContractCompat.Channels.CONTENT_URI,
            channel.toContentValues(),
        ) ?: return null

        val channelId = ContentUris.parseId(uri)
        try {
            val logo = BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)
            if (logo != null) {
                ChannelLogoUtils.storeChannelLogo(context, channelId, logo)
            }
            TvContractCompat.requestChannelBrowsable(context, channelId)
        } catch (e: Exception) {
            Log.w(TAG, "Unable to set channel logo/browsable: ${e.message}")
        }
        return channelId
    }

    private fun syncPreviewChannel(programs: List<Map<String, Any?>>) {
        try {
            val channelId = getOrCreateDefaultChannelId() ?: return
            context.contentResolver.delete(
                TvContractCompat.PreviewPrograms.CONTENT_URI,
                "${TvContractCompat.PreviewPrograms.COLUMN_CHANNEL_ID}=?",
                arrayOf(channelId.toString()),
            )
            programs.forEachIndexed { index, data ->
                val internalId = (data["internalId"] as? String)?.trim().orEmpty()
                val title = (data["title"] as? String)?.trim().orEmpty()
                val intentUriStr = (data["intentUri"] as? String)?.trim().orEmpty()
                if (internalId.isEmpty() || title.isEmpty() || intentUriStr.isEmpty()) {
                    return@forEachIndexed
                }
                val description = (data["description"] as? String).orEmpty()
                val posterArtUri = (data["posterArtUri"] as? String).orEmpty()
                val isSerie = data["isSerie"] as? Boolean ?: false
                val positionMs = (data["positionMs"] as? Number)?.toInt() ?: 0
                val durationMs = (data["durationMs"] as? Number)?.toInt() ?: 0

                val builder = PreviewProgram.Builder()
                    .setChannelId(channelId)
                    .setType(
                        if (isSerie) TvContractCompat.PreviewPrograms.TYPE_TV_EPISODE
                        else TvContractCompat.PreviewPrograms.TYPE_MOVIE,
                    )
                    .setTitle(title)
                    .setDescription(description)
                    .setInternalProviderId(internalId)
                    .setIntentUri(Uri.parse(intentUriStr))
                    .setPosterArtAspectRatio(
                        TvContractCompat.PreviewPrograms.ASPECT_RATIO_16_9,
                    )
                    .setWeight(programs.size - index)

                if (posterArtUri.isNotEmpty()) {
                    builder.setPosterArtUri(Uri.parse(posterArtUri))
                }
                if (durationMs > 0) {
                    builder.setDurationMillis(durationMs)
                }
                if (positionMs > 0) {
                    builder.setLastPlaybackPositionMillis(positionMs)
                }

                context.contentResolver.insert(
                    TvContractCompat.PreviewPrograms.CONTENT_URI,
                    builder.build().toContentValues(),
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "Unable to sync Preview Channel: ${e.message}")
        }
    }

    private fun findProgramId(internalId: String): Long? {
        return listExistingPrograms()[internalId]
    }

    private fun listExistingPrograms(): Map<String, Long> {
        val result = mutableMapOf<String, Long>()
        context.contentResolver.query(
            TvContractCompat.WatchNextPrograms.CONTENT_URI,
            PROJECTION,
            null,
            null,
            null,
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndex(TvContractCompat.WatchNextPrograms._ID)
            val providerIdx = cursor.getColumnIndex(
                TvContractCompat.WatchNextPrograms.COLUMN_INTERNAL_PROVIDER_ID
            )
            while (cursor.moveToNext()) {
                if (idIdx >= 0 && providerIdx >= 0) {
                    val rowId = cursor.getLong(idIdx)
                    val providerId = cursor.getString(providerIdx)
                    if (!providerId.isNullOrEmpty()) {
                        result[providerId] = rowId
                    }
                }
            }
        }
        return result
    }
}
