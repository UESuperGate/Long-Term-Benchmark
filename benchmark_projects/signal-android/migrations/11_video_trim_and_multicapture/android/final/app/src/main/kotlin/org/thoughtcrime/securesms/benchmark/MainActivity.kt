package org.thoughtcrime.securesms.benchmark

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.text.Editable
import android.text.TextWatcher
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.WindowInsets
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import org.thoughtcrime.securesms.dependencies.AppDependencies

/** Launcher activity (v8.32.0 final): renders interactive camera, tray, trim bar, and edit controls bound to VideoTrimSendOwner. */
class MainActivity : Activity() {
    private lateinit var owner: VideoTrimSendOwner
    private lateinit var stepView: TextView
    private lateinit var contentContainer: LinearLayout
    private lateinit var messageInputView: EditText
    private val captionInputs = linkedMapOf<String, EditText>()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentStepLabel: String = "Ready"
    private var suppressTextEvents: Boolean = false
    private var photoCaptureSeq: Int = 0
    private var videoCaptureSeq: Int = 0
    private var lastMountCount: Int = 0

    fun pageOwner(): VideoTrimSendOwner = owner

    fun renderLiveState(stepLabel: String, @Suppress("UNUSED_PARAMETER") snapshotJson: String) {
        currentStepLabel = stepLabel
        refreshUi()
    }

    private fun View.bindId(id: String): View {
        contentDescription = id
        tag = id
        return this
    }

    private fun makeInput(id: String, hintText: String): EditText = EditText(this).apply {
        hint = hintText
        bindId(id)
        showSoftInputOnFocus = false
        textSize = 13f
        setPadding(12, 10, 12, 10)
        setBackgroundColor(Color.WHITE)
    }

    private fun detachParent(view: View) {
        (view.parent as? ViewGroup)?.removeView(view)
    }

    private fun syncMountReset() {
        val methods = owner.invokedMethods()
        var count = 0
        for (i in 0 until methods.length()) {
            if (methods.optString(i) == "VideoTrimSendOwner.mount") {
                count += 1
            }
        }
        if (count != lastMountCount) {
            lastMountCount = count
            photoCaptureSeq = 0
            videoCaptureSeq = 0
            captionInputs.values.forEach { detachParent(it) }
            captionInputs.clear()
            suppressTextEvents = true
            messageInputView.setText("")
            suppressTextEvents = false
        }
    }

    private fun handleSystemBack() {
        owner.dispatch(JSONObject().put("name", "navigateBack"))
        currentStepLabel = "ui: navigateBack"
        refreshUi()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
            handleSystemBack()
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        handleSystemBack()
    }

    private fun captionInputFor(uri: String): EditText {
        return captionInputs.getOrPut(uri) {
            makeInput("tray_item_caption_input_$uri", "Caption for $uri").apply {
                addTextChangedListener(object : TextWatcher {
                    override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                    override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                    override fun afterTextChanged(s: Editable?) {
                        if (suppressTextEvents) return
                        val txt = s?.toString() ?: ""
                        owner.dispatch(
                            JSONObject()
                                .put("name", "setItemCaption")
                                .put("uri", uri)
                                .put("caption", if (txt.isEmpty()) JSONObject.NULL else txt)
                        )
                        currentStepLabel = "ui: setItemCaption"
                        mainHandler.post { refreshUi() }
                    }
                })
            }
        }
    }

    private fun refreshUi() {
        syncMountReset()
        stepView.text = "Signal Video Trim (v8.32.0 final) · $currentStepLabel"
        detachParent(messageInputView)
        captionInputs.values.forEach { detachParent(it) }
        contentContainer.removeAllViews()

        val snap = owner.snapshot()
        val route = snap.optString("currentRoute", "")
        val camera = snap.optJSONObject("camera") ?: JSONObject()
        val tray = snap.optJSONObject("tray") ?: JSONObject()
        val edit = snap.optJSONObject("edit") ?: JSONObject()
        val transcode = snap.optJSONObject("transcode") ?: JSONObject()

        // Top navigation bar
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 4, 0, 8)
        }
        topRow.addView(Button(this).apply {
            text = "Open Camera"
            bindId("camera_open_btn")
            setOnClickListener {
                owner.dispatch(JSONObject().put("name", "openCamera"))
                currentStepLabel = "ui: openCamera"
                refreshUi()
            }
        })
        if (route == "Edit") {
            topRow.addView(Button(this).apply {
                text = "← Back"
                bindId("edit_back_btn")
                setOnClickListener { handleSystemBack() }
            })
        }
        if (route != "Closed") {
            topRow.addView(Button(this).apply {
                text = "Close"
                bindId("flow_close_btn")
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "closeFlow"))
                    currentStepLabel = "ui: closeFlow"
                    refreshUi()
                }
            })
        }
        contentContainer.addView(topRow)

        val quality = edit.optString("sentMediaQuality", "STANDARD")
        val viewOnce = edit.optBoolean("isViewOnceEnabled", false)
        val isSending = edit.optBoolean("isSending", false)
        val isSent = edit.optBoolean("isSent", false)
        val transcodeStatus = transcode.optString("status", "idle")
        contentContainer.addView(TextView(this).apply {
            text = "Route: $route | Tray: ${tray.optInt("count", 0)}/${tray.optInt("maxSelection", 32)} | Quality: $quality | ViewOnce: $viewOnce | Transcode: $transcodeStatus (sending=$isSending, sent=$isSent)"
            textSize = 12f
            setPadding(10, 8, 10, 8)
            setBackgroundColor(Color.parseColor("#EEF2F7"))
        })

        if (route == "Capture.Camera") {
            val camCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(14, 14, 14, 14)
                setBackgroundColor(Color.parseColor("#F0F7F4"))
            }
            val mode = camera.optString("selectedCameraMode", "PHOTO")
            val isRecording = camera.optBoolean("isRecording", false)
            camCard.addView(TextView(this).apply {
                text = "Camera HUD · mode=$mode | multi=${camera.optString("multiCaptureMode", "OFF")} | recording=$isRecording | count=${camera.optInt("selectedMediaCount", 0)}"
                textSize = 13f
                setPadding(0, 0, 0, 6)
            })

            if (camera.optBoolean("multiCaptureToggleVisible", false)) {
                camCard.addView(Button(this).apply {
                    text = "Multi-Capture: ${camera.optString("multiCaptureMode", "OFF")}"
                    bindId("camera_multicapture_toggle")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "toggleMultiCapture"))
                        currentStepLabel = "ui: toggleMultiCapture"
                        refreshUi()
                    }
                })
            }

            if (!isRecording) {
                val modeRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                modeRow.addView(Button(this).apply {
                    text = if (mode == "PHOTO") "[Photo]" else "Photo"
                    bindId("camera_mode_PHOTO")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "setCameraMode").put("mode", "PHOTO"))
                        currentStepLabel = "ui: setCameraMode PHOTO"
                        refreshUi()
                    }
                })
                modeRow.addView(Button(this).apply {
                    text = if (mode == "VIDEO") "[Video]" else "Video"
                    bindId("camera_mode_VIDEO")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "setCameraMode").put("mode", "VIDEO"))
                        currentStepLabel = "ui: setCameraMode VIDEO"
                        refreshUi()
                    }
                })
                camCard.addView(modeRow)

                if (mode == "PHOTO") {
                    camCard.addView(Button(this).apply {
                        text = "Capture Photo"
                        bindId("camera_capture_photo_btn")
                        setOnClickListener {
                            photoCaptureSeq += 1
                            val uri = "content://media/photo/$photoCaptureSeq"
                            owner.dispatch(JSONObject().put("name", "capturePhoto").put("uri", uri))
                            currentStepLabel = "ui: capturePhoto $uri"
                            refreshUi()
                        }
                    })
                } else {
                    val vidRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                    vidRow.addView(Button(this).apply {
                        text = "Capture Video"
                        bindId("camera_capture_video_btn")
                        setOnClickListener {
                            videoCaptureSeq += 1
                            val uri = "content://media/video/$videoCaptureSeq"
                            val info = AppDependencies.mediaDecoder.inspectVideo(uri)
                            val durationMs = (info?.durationUs ?: 10_000_000L) / 1000L
                            val sizeBytes = info?.sizeBytes ?: 4_000_000L
                            owner.dispatch(
                                JSONObject()
                                    .put("name", "captureVideo")
                                    .put("uri", uri)
                                    .put("durationMs", durationMs)
                                    .put("size", sizeBytes)
                            )
                            currentStepLabel = "ui: captureVideo $uri"
                            refreshUi()
                        }
                    })
                    vidRow.addView(Button(this).apply {
                        text = "Start Recording"
                        bindId("camera_start_recording_btn")
                        setOnClickListener {
                            owner.dispatch(JSONObject().put("name", "startRecording"))
                            currentStepLabel = "ui: startRecording"
                            refreshUi()
                        }
                    })
                    camCard.addView(vidRow)
                }
            }

            if (camera.optBoolean("canDisplayNextButton", false)) {
                camCard.addView(Button(this).apply {
                    text = "Next (${camera.optInt("selectedMediaCount", 0)})"
                    bindId("camera_next_btn")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "cameraNext"))
                        currentStepLabel = "ui: cameraNext"
                        refreshUi()
                    }
                })
            }
            contentContainer.addView(camCard)
        }

        if (route == "Edit") {
            val focusedUri = if (tray.isNull("focusedUri")) "" else tray.optString("focusedUri", "")
            val items = tray.optJSONArray("items") ?: JSONArray()
            var focusedIsVideo = false
            var focusedIsMuted = false
            for (i in 0 until items.length()) {
                val it = items.getJSONObject(i)
                if (it.optString("uri") == focusedUri) {
                    focusedIsVideo = it.optString("editorKind") == "VideoTrim" ||
                        it.optString("contentType").startsWith("video/")
                    focusedIsMuted = it.optBoolean("isMuted", false)
                    break
                }
            }

            val editCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(14, 14, 14, 14)
                setBackgroundColor(Color.parseColor("#F5F8FF"))
            }

            val qualRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            qualRow.addView(Button(this).apply {
                text = if (quality == "STANDARD") "[Standard]" else "Standard"
                bindId("edit_quality_STANDARD")
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "setMediaQuality").put("quality", "STANDARD"))
                    currentStepLabel = "ui: setMediaQuality STANDARD"
                    refreshUi()
                }
            })
            qualRow.addView(Button(this).apply {
                text = if (quality == "HIGH") "[High]" else "High"
                bindId("edit_quality_HIGH")
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "setMediaQuality").put("quality", "HIGH"))
                    currentStepLabel = "ui: setMediaQuality HIGH"
                    refreshUi()
                }
            })
            editCard.addView(qualRow)

            val actionRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            actionRow.addView(Button(this).apply {
                text = if (viewOnce) "ViewOnce: ON" else "ViewOnce: OFF"
                bindId("edit_view_once_toggle")
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "toggleViewOnce"))
                    currentStepLabel = "ui: toggleViewOnce"
                    refreshUi()
                }
            })
            if (focusedIsVideo) {
                actionRow.addView(Button(this).apply {
                    text = if (focusedIsMuted) "Unmute" else "Mute"
                    bindId("edit_video_mute_toggle")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "toggleVideoMuted"))
                        currentStepLabel = "ui: toggleVideoMuted"
                        refreshUi()
                    }
                })
            }
            actionRow.addView(Button(this).apply {
                text = "Send"
                bindId("edit_send_btn")
                setOnClickListener {
                    owner.dispatch(JSONObject().put("name", "commitSend"))
                    currentStepLabel = "ui: commitSend"
                    refreshUi()
                }
            })
            if (isSending || transcodeStatus == "running") {
                actionRow.addView(Button(this).apply {
                    text = "Abort"
                    bindId("edit_abort_transcode_btn")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "abortTranscode"))
                        currentStepLabel = "ui: abortTranscode"
                        refreshUi()
                    }
                })
            }
            editCard.addView(actionRow)

            if (!viewOnce) {
                val msg = if (edit.isNull("message")) "" else edit.optString("message", "")
                if (!messageInputView.isFocused && messageInputView.text.toString() != msg) {
                    suppressTextEvents = true
                    messageInputView.setText(msg)
                    messageInputView.setSelection(msg.length)
                    suppressTextEvents = false
                }
                editCard.addView(messageInputView)
            }

            if (edit.optBoolean("timelineVisible", false)) {
                val trimBar = edit.optJSONObject("trimBar") ?: JSONObject()
                val tooltip = trimBar.optJSONObject("tooltip") ?: JSONObject()
                val hint = if (edit.isNull("sizeHintText")) "" else edit.optString("sizeHintText", "")
                val trimCard = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(10, 10, 10, 10)
                    setBackgroundColor(Color.parseColor("#E6EEFF"))
                }
                trimCard.addView(TextView(this).apply {
                    text = "TrimBar: ${trimBar.optLong("startUs")}..${trimBar.optLong("endUs")} / ${trimBar.opt("durationUs")} | playhead=${trimBar.optLong("playheadUs")} | $hint"
                    textSize = 12f
                })
                if (tooltip.optBoolean("visible", false)) {
                    trimCard.addView(TextView(this).apply {
                        text = "Tooltip: ${tooltip.optString("handle")} @ ${tooltip.optString("formattedTime")} (${tooltip.optString("trimmedDurationFormatted")})"
                        textSize = 12f
                        setTextColor(Color.parseColor("#1A5276"))
                    })
                }
                val handleRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                handleRow.addView(Button(this).apply {
                    text = "Press Start"
                    bindId("trim_press_handle_START")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "pressHandle").put("target", "START"))
                        currentStepLabel = "ui: pressHandle START"
                        refreshUi()
                    }
                })
                handleRow.addView(Button(this).apply {
                    text = "Press End"
                    bindId("trim_press_handle_END")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "pressHandle").put("target", "END"))
                        currentStepLabel = "ui: pressHandle END"
                        refreshUi()
                    }
                })
                handleRow.addView(Button(this).apply {
                    text = "Press Head"
                    bindId("trim_press_handle_PLAYHEAD")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "pressHandle").put("target", "PLAYHEAD"))
                        currentStepLabel = "ui: pressHandle PLAYHEAD"
                        refreshUi()
                    }
                })
                handleRow.addView(Button(this).apply {
                    text = "Release"
                    bindId("trim_release_handle_btn")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "releaseHandle"))
                        currentStepLabel = "ui: releaseHandle"
                        refreshUi()
                    }
                })
                trimCard.addView(handleRow)
                editCard.addView(trimCard)
            }

            // Tray items
            for (i in 0 until items.length()) {
                val item = items.getJSONObject(i)
                val uri = item.getString("uri")
                val cap = if (item.isNull("caption")) "" else item.optString("caption", "")
                val itemCard = LinearLayout(this).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(10, 10, 10, 10)
                    setBackgroundColor(Color.parseColor("#F9F9FC"))
                }
                val itemRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                itemRow.addView(Button(this).apply {
                    text = "${if (uri == focusedUri) "[Focused]" else "Focus"} $uri"
                    bindId("tray_item_focus_$uri")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "focusMedia").put("uri", uri))
                        currentStepLabel = "ui: focusMedia $uri"
                        refreshUi()
                    }
                })
                itemRow.addView(Button(this).apply {
                    text = "Remove"
                    bindId("tray_item_remove_$uri")
                    setOnClickListener {
                        owner.dispatch(JSONObject().put("name", "removeMedia").put("uri", uri))
                        currentStepLabel = "ui: removeMedia $uri"
                        refreshUi()
                    }
                })
                itemCard.addView(itemRow)

                if (items.length() > 1) {
                    val reorderRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
                    for (j in 0 until items.length()) {
                        if (j == i) continue
                        reorderRow.addView(Button(this).apply {
                            text = "Move #$i→#$j"
                            bindId("tray_reorder_${i}_to_${j}")
                            setOnClickListener {
                                owner.dispatch(
                                    JSONObject()
                                        .put("name", "reorderMedia")
                                        .put("fromIndex", i)
                                        .put("toIndex", j)
                                )
                                currentStepLabel = "ui: reorderMedia $i->$j"
                                refreshUi()
                            }
                        })
                    }
                    itemCard.addView(reorderRow)
                }

                val capView = captionInputFor(uri)
                if (!capView.isFocused && capView.text.toString() != cap) {
                    suppressTextEvents = true
                    capView.setText(cap)
                    capView.setSelection(cap.length)
                    suppressTextEvents = false
                }
                itemCard.addView(capView)
                editCard.addView(itemCard)
            }
            contentContainer.addView(editCard)
        }
    }

    /** targetSdk 37 lays out edge-to-edge, so the root must inset itself below the status bar. */
    private fun View.padForSystemBars() {
        val left = paddingLeft
        val top = paddingTop
        val right = paddingRight
        val bottom = paddingBottom
        setOnApplyWindowInsetsListener { v, insets ->
            val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
            insets
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        owner = VideoTrimSendOwner(this)
        if (Build.VERSION.SDK_INT >= 33) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(0) {
                handleSystemBack()
            }
        }
        messageInputView = makeInput("edit_message_input", "Add message...").apply {
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    if (suppressTextEvents) return
                    val txt = s?.toString() ?: ""
                    owner.dispatch(JSONObject().put("name", "setMessage").put("text", txt))
                    currentStepLabel = "ui: setMessage"
                    mainHandler.post { refreshUi() }
                }
            })
        }

        val managed = intent.getBooleanExtra("ltbManagedByHarness", false)
        if (!managed) {
            owner.mount(JSONObject().put("isCameraFirst", true))
            owner.dispatch(JSONObject().put("name", "openCamera"))
        }
        stepView = TextView(this).apply {
            text = "Signal Video Trim (v8.32.0 final)"
            textSize = 15f
            setPadding(0, 0, 0, 8)
        }
        contentContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 36, 24, 24)
            addView(stepView)
            addView(ScrollView(this@MainActivity).apply { addView(contentContainer) })
        }
        root.padForSystemBars()
        setContentView(root)
        if (!managed) {
            currentStepLabel = "preview"
            refreshUi()
        }
    }
}
