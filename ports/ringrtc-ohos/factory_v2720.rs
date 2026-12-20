// SPDX-License-Identifier: AGPL-3.0-only
// Ownership boundary for an OHOS client. Call each handle on its owning thread.
use crate::{
    common::{Result, CallConfig, DataMode},
    core::signaling,
    webrtc::{
        self,
        media::{VideoFrame, VideoPixelFormat},
        peer_connection_factory::{
            AudioConfig, AudioJitterBufferConfig, IceServer, PeerConnectionFactory,
            RffiPeerConnectionKind,
        },
        peer_connection_observer::{
            IceConnectionState, NetworkRoute, PeerConnectionObserver, PeerConnectionObserverTrait,
        },
        sdp_observer::{create_csd_observer, create_ssd_observer},
    },
};
use std::{
    ffi::{c_char, CString},
    net::SocketAddr,
    ptr,
    sync::{Arc, Mutex},
    thread,
    time::{Duration, Instant},
};

// The following KDF is copied from the source-pinned upstream connection.rs.
// Component peers use fresh ephemeral keys and public fixture identity bytes;
// this proves transport negotiation only, never Signal account authentication.
use hkdf::Hkdf;
use sha2::Sha256;
use x25519_dalek::{PublicKey, StaticSecret};
use rand::{rand_core::UnwrapErr, rngs::SysRng};
use crate::{error::RingRtcError, webrtc::sdp_observer::{SrtpCryptoSuite, SrtpKey}};

struct ProbeSrtpKeys { offer_key: SrtpKey, answer_key: SrtpKey }
impl Drop for ProbeSrtpKeys {
    fn drop(&mut self) {
        self.offer_key.key.fill(0); self.offer_key.salt.fill(0);
        self.answer_key.key.fill(0); self.answer_key.salt.fill(0);
    }
}

fn negotiate_probe_srtp_keys(
    local_secret: &StaticSecret,
    remote_public_key: &[u8],
    caller_identity_key: &[u8],
    callee_identity_key: &[u8],
) -> Result<ProbeSrtpKeys> {
    // info!("Negotiating SRTP keys using local_public_key: {:?}, remote_public_key: {:?}, caller_identity_key: {:?}, callee_identity_key: {:?}",
    //     PublicKey::from(local_secret).as_bytes(), remote_public_key, caller_identity_key, callee_identity_key);

    let remote_public_key = {
        let mut array = [0u8; 32];
        if remote_public_key.len() == array.len() {
            array.copy_from_slice(remote_public_key);
            Ok(PublicKey::from(array))
        } else { Err(()) }
    }
    .map_err(|_| RingRtcError::InvalidRemoteSrtpKey)?;

    let shared_secret = local_secret.diffie_hellman(&remote_public_key);
    if !shared_secret.was_contributory() {
        return Err(RingRtcError::InvalidRemoteSrtpKey.into());
    }

    let hkdf_salt = vec![0u8; 32];
    let hkdf_info_prefix = "Signal_Calling_20200807_SignallingDH_SRTPKey_KDF";
    let mut hkdf_info = Vec::with_capacity(
        hkdf_info_prefix.len() + caller_identity_key.len() + callee_identity_key.len(),
    );
    hkdf_info.extend_from_slice(hkdf_info_prefix.as_bytes());
    hkdf_info.extend_from_slice(caller_identity_key);
    hkdf_info.extend_from_slice(callee_identity_key);
    let hkdf = Hkdf::<Sha256>::new(Some(&hkdf_salt), shared_secret.as_bytes());

    const SUITE: SrtpCryptoSuite = SrtpCryptoSuite::AeadAes256Gcm;
    const KEY_SIZE: usize = SUITE.key_size();
    const SALT_SIZE: usize = SUITE.salt_size();
    let mut material = vec![0; KEY_SIZE + SALT_SIZE + KEY_SIZE + SALT_SIZE];
    hkdf.expand(&hkdf_info, &mut material)
        .map_err(|_| RingRtcError::SrtpKeyNegotiationFailure)?;
    let (offer_key, okm) = material.split_at(KEY_SIZE);
    let (offer_salt, okm) = okm.split_at(SALT_SIZE);
    let (answer_key, okm) = okm.split_at(KEY_SIZE);
    let (answer_salt, _) = okm.split_at(SALT_SIZE);

    let result = ProbeSrtpKeys {
        offer_key: SrtpKey {
            suite: SUITE,
            key: offer_key.to_vec(),
            salt: offer_salt.to_vec(),
        },
        answer_key: SrtpKey {
            suite: SUITE,
            key: answer_key.to_vec(),
            salt: answer_salt.to_vec(),
        },
    };
    material.fill(0);
    Ok(result)
}

pub struct Factory {
    inner: PeerConnectionFactory,
}

/// Minimal observer for PeerConnection createOffer / local answer probes.
struct OfferObserver {
    label: &'static str,
}

impl PeerConnectionObserverTrait for OfferObserver {
    fn log_id(&self) -> &dyn std::fmt::Display {
        &self.label
    }
    fn handle_ice_candidate_gathered(
        &mut self,
        _ice_candidate: signaling::IceCandidate,
        _sdp_for_logging: &str,
        _relay_protocol: Option<crate::webrtc::peer_connection_observer::TransportProtocol>,
    ) -> Result<()> {
        Ok(())
    }
    fn handle_ice_candidate_removed(&mut self, _removed_address: SocketAddr) -> Result<()> {
        Ok(())
    }
    fn handle_ice_connection_state_changed(&mut self, _new_state: IceConnectionState) -> Result<()> {
        Ok(())
    }
    fn handle_ice_network_route_changed(&mut self, _network_route: NetworkRoute) -> Result<()> {
        Ok(())
    }
}

#[derive(Default)]
struct IceProbeShared {
    candidates: Vec<String>,
    states: Vec<&'static str>,
}

fn ice_state_name(state: IceConnectionState) -> &'static str {
    match state {
        IceConnectionState::New => "new",
        IceConnectionState::Checking => "checking",
        IceConnectionState::Connected => "connected",
        IceConnectionState::Completed => "completed",
        IceConnectionState::Failed => "failed",
        IceConnectionState::Disconnected => "disconnected",
        IceConnectionState::Closed => "closed",
        IceConnectionState::Max => "max",
    }
}

/// Collects ICE candidates and connection states for same-process host ICE probe.
struct IceObserver {
    label: &'static str,
    shared: Arc<Mutex<IceProbeShared>>,
}

impl PeerConnectionObserverTrait for IceObserver {
    fn log_id(&self) -> &dyn std::fmt::Display {
        &self.label
    }
    fn handle_ice_candidate_gathered(
        &mut self,
        _ice_candidate: signaling::IceCandidate,
        sdp_for_logging: &str,
        _relay_protocol: Option<crate::webrtc::peer_connection_observer::TransportProtocol>,
    ) -> Result<()> {
        if let Ok(mut guard) = self.shared.lock() {
            if !sdp_for_logging.is_empty() {
                guard.candidates.push(sdp_for_logging.to_string());
            }
        }
        Ok(())
    }
    fn handle_ice_candidate_removed(&mut self, _removed_address: SocketAddr) -> Result<()> {
        Ok(())
    }
    fn handle_ice_connection_state_changed(&mut self, new_state: IceConnectionState) -> Result<()> {
        if let Ok(mut guard) = self.shared.lock() {
            guard.states.push(ice_state_name(new_state));
        }
        Ok(())
    }
    fn handle_ice_network_route_changed(&mut self, _network_route: NetworkRoute) -> Result<()> {
        Ok(())
    }
}

fn error(output: *mut *mut c_char, message: String) {
    if !output.is_null() {
        let text = CString::new(message.replace('\0', " ")).unwrap();
        unsafe { *output = text.into_raw(); }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn ringrtc_ohos_factory_create(output: *mut *mut c_char) -> *mut Factory {
    if !output.is_null() {
        unsafe { *output = ptr::null_mut(); }
    }
    let result = std::panic::catch_unwind(|| {
        let config = AudioConfig::default();
        let inner = PeerConnectionFactory::new(&config, false, "", None)?;
        anyhow::ensure!(
            inner.audio_backend().as_deref() == Some("ohaudio"),
            "OHAudio backend unavailable"
        );
        Ok::<_, anyhow::Error>(Box::into_raw(Box::new(Factory { inner })))
    });
    match result {
        Ok(Ok(factory)) => factory,
        Ok(Err(e)) => {
            error(output, format!("{e:#}"));
            ptr::null_mut()
        }
        Err(_) => {
            error(output, "RingRTC factory panicked".into());
            ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ringrtc_ohos_factory_devices(
    factory: *mut Factory,
    output: *mut *mut c_char,
) -> i32 {
    if factory.is_null() || output.is_null() {
        return -1;
    }
    unsafe { *output = ptr::null_mut(); }
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let factory = unsafe { &mut *factory };
        // Upstream ADM queues its initial input/output cache refreshes, then
        // signals factory startup before the worker processes those events.
        // Observe real caches for a bounded startup window; never synthesize a
        // default device when a platform actually has no route.
        let started = Instant::now();
        let mut enumeration_attempts = 0u32;
        let (inputs, outputs) = loop {
            enumeration_attempts += 1;
            let inputs = factory.inner.get_audio_recording_devices()?;
            let outputs = factory.inner.get_audio_playout_devices()?;
            if (!inputs.is_empty() && !outputs.is_empty())
                || started.elapsed() >= Duration::from_secs(2)
            {
                break (inputs, outputs);
            }
            thread::sleep(Duration::from_millis(20));
        };
        let devices = |items: Vec<crate::webrtc::peer_connection_factory::AudioDevice>| {
            items
                .into_iter()
                .map(|d| serde_json::json!({"name":d.name,"id":d.unique_id}))
                .collect::<Vec<_>>()
        };
        Ok::<_, anyhow::Error>(
            serde_json::json!({
                "backend": factory.inner.audio_backend(),
                "enumerationAttempts": enumeration_attempts,
                "enumerationElapsedMs": started.elapsed().as_millis(),
                "inputs": devices(inputs),
                "outputs": devices(outputs)
            })
            .to_string(),
        )
    }));
    match result {
        Ok(Ok(text)) => {
            error(output, text);
            0
        }
        Ok(Err(e)) => {
            error(output, format!("{e:#}"));
            -2
        }
        Err(_) => {
            error(output, "RingRTC device enumeration panicked".into());
            -3
        }
    }
}

/// Real PeerConnection createOffer: audio-only by default.
/// Use ringrtc_ohos_factory_create_video_offer for m=video scaffolding.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ringrtc_ohos_factory_create_offer(
    factory: *mut Factory,
    output: *mut *mut c_char,
) -> i32 {
    unsafe { create_offer_inner(factory, output, false) }
}

/// Audio+video createOffer / setLocal / setRemote / createAnswer round-trip.
/// Synthetic I420 frames are pushed only after local description (avoids early VideoSource crash).
/// Not OH Camera pixels; no ICE/RTP. agentResult stays false.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ringrtc_ohos_factory_create_video_offer(
    factory: *mut Factory,
    output: *mut *mut c_char,
) -> i32 {
    unsafe { create_offer_inner(factory, output, true) }
}

unsafe fn create_offer_inner(
    factory: *mut Factory,
    output: *mut *mut c_char,
    with_video: bool,
) -> i32 {
    if factory.is_null() || output.is_null() {
        return -1;
    }
    unsafe { *output = ptr::null_mut(); }
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let factory = unsafe { &mut *factory };
        let audio = factory.inner.create_outgoing_audio_track()?;
        // Keep VideoSource alive for the whole PC lifetime when video is enabled.
        // V4's source-defined SDP includes a video m-line even for an audio
        // call. Provision its real transceiver, leaving capture disabled.
        let video_source = Some(factory.inner.create_outgoing_video_source()?);
        let video = match &video_source {
            Some(source) => Some(factory.inner.create_outgoing_video_track(source)?),
            None => None,
        };

        if let Some(track) = &video { track.set_enabled(with_video); }
        let mut observer_a = Box::new(OfferObserver { label: "ohos-offer-a" });
        let pc_observer_a = PeerConnectionObserver::new(
            webrtc::ptr::Borrowed::from_ptr(&*observer_a),
            false,
            false,
            false,
        )?;
        let pc_a = factory.inner.create_peer_connection(
            pc_observer_a,
            RffiPeerConnectionKind::Direct,
            &AudioJitterBufferConfig::default(),
            5000,
            &[IceServer::none()],
            audio.clone(),
            video.clone(),
        )?;

        // Exact start_outgoing_child precondition: asymmetric V4 has an
        // additional send-only video m-line, even when capture is disabled.
        anyhow::ensure!(pc_a.create_send_only_transceiver(), "Could not create source-required send-only transceiver");
        let csd = create_csd_observer(Some(true));
        pc_a.create_offer(&csd);
        let offer = csd.get_result()?;
        let offer_sdp = offer.to_sdp()?;
        // Source-matched SRTP negotiation for isolated component peers only.
        let call_config = CallConfig::default();
        let secret_a = StaticSecret::random_from_rng(&mut UnwrapErr(SysRng));
        let secret_b = StaticSecret::random_from_rng(&mut UnwrapErr(SysRng));
        let public_a = PublicKey::from(&secret_a);
        let public_b = PublicKey::from(&secret_b);
        let keys_a = negotiate_probe_srtp_keys(&secret_a, public_b.as_bytes(), b"ohos-component-caller", b"ohos-component-callee")?;
        let keys_b = negotiate_probe_srtp_keys(&secret_b, public_a.as_bytes(), b"ohos-component-caller", b"ohos-component-callee")?;
        anyhow::ensure!(keys_a.offer_key == keys_b.offer_key && keys_a.answer_key == keys_b.answer_key, "independent SRTP key agreement differs");
        let offer_v4 = offer.to_v4(public_a.as_bytes().to_vec(), &call_config, DataMode::Normal)?;
        let mut local_offer = crate::webrtc::sdp_observer::SessionDescription::offer_from_v4(
            &offer_v4, &call_config, true)?;
        local_offer.disable_dtls_and_set_srtp_key(&keys_a.offer_key)?;
        let has_audio = offer_sdp.contains("m=audio");
        let has_video = offer_sdp.contains("m=video");
        anyhow::ensure!(has_audio, "offer missing m=audio");
        if with_video {
            anyhow::ensure!(has_video, "offer missing m=video");
        }

        let ssd_local = create_ssd_observer();
        pc_a.set_local_description(&ssd_local, local_offer);
        ssd_local.get_result()?;

        let (width, height) = (160u32, 120u32);
        let mut frames_pushed = 0u32;
        if let Some(source) = &video_source {
            let mut i420 = vec![128u8; (width * height * 3 / 2) as usize];
            for y in 0..height {
                for x in 0..width {
                    i420[(y * width + x) as usize] = ((x + y) % 255) as u8;
                }
            }
            for _ in 0..3 {
                source.push_frame(VideoFrame::copy_from_slice(
                    width,
                    height,
                    VideoPixelFormat::I420,
                    &i420,
                ));
                frames_pushed += 1;
            }
        }

        let mut observer_b = Box::new(OfferObserver { label: "ohos-offer-b" });
        let pc_observer_b = PeerConnectionObserver::new(
            webrtc::ptr::Borrowed::from_ptr(&*observer_b),
            false,
            false,
            false,
        )?;
        // Answer side: audio only; still expects m=video if offer had video (recvonly).
        let audio_b = factory.inner.create_outgoing_audio_track()?;
        let video_source_b = factory.inner.create_outgoing_video_source()?;
        let video_b = factory.inner.create_outgoing_video_track(&video_source_b)?;
        video_b.set_enabled(false);
        let pc_b = factory.inner.create_peer_connection(
            pc_observer_b,
            RffiPeerConnectionKind::Direct,
            &AudioJitterBufferConfig::default(),
            5000,
            &[IceServer::none()],
            audio_b,
            Some(video_b.clone()),
        )?;

        let mut offer_again =
            crate::webrtc::sdp_observer::SessionDescription::offer_from_v4(&offer_v4, &call_config, false)?;
        offer_again.disable_dtls_and_set_srtp_key(&keys_b.offer_key)?;
        let ssd_remote = create_ssd_observer();
        pc_b.set_remote_description(&ssd_remote, offer_again);
        ssd_remote.get_result()?;

        let csd_answer = create_csd_observer(Some(true));
        pc_b.create_answer(&csd_answer);
        let answer = csd_answer.get_result()?;
        let answer_sdp = answer.to_sdp()?;
        let answer_v4 = answer.to_v4(public_b.as_bytes().to_vec(), &call_config, DataMode::Normal)?;
        let mut local_answer = crate::webrtc::sdp_observer::SessionDescription::answer_from_v4(
            &answer_v4, &call_config, true)?;
        local_answer.disable_dtls_and_set_srtp_key(&keys_b.answer_key)?;
        anyhow::ensure!(answer_sdp.contains("m=audio"), "answer missing m=audio");
        if with_video {
            anyhow::ensure!(answer_sdp.contains("m=video"), "answer missing m=video");
        }

        let ssd_answer_local = create_ssd_observer();
        pc_b.set_local_description(&ssd_answer_local, local_answer);
        ssd_answer_local.get_result()?;

        let mut answer_for_a =
            crate::webrtc::sdp_observer::SessionDescription::answer_from_v4(&answer_v4, &call_config, false)?;
        answer_for_a.disable_dtls_and_set_srtp_key(&keys_a.answer_key)?;
        let ssd_answer_remote = create_ssd_observer();
        pc_a.set_remote_description(&ssd_answer_remote, answer_for_a);
        ssd_answer_remote.get_result()?;

        drop(pc_a);
        drop(pc_b);
        drop(observer_a);
        drop(observer_b);
        drop(video);
        drop(video_source);

        Ok::<_, anyhow::Error>(
            serde_json::json!({
                "backend": factory.inner.audio_backend(),
                "offerBytes": offer_sdp.len(),
                "answerBytes": answer_sdp.len(),
                "hasAudio": has_audio,
                "hasVideo": has_video,
                "framesPushed": frames_pushed,
                "videoWidth": if with_video { width } else { 0 },
                "videoHeight": if with_video { height } else { 0 },
                "localOfferAnswer": true,
                "offerHead": offer_sdp.lines().take(3).collect::<Vec<_>>().join("\\n"),
                "answerHead": answer_sdp.lines().take(3).collect::<Vec<_>>().join("\\n"),
                "agentResult": false,
                "productParityClaim": false,
                "simulation": false,
                "componentSrtpKeyAgreement": true,
                "localEphemeralKeysOnly": true,
                "accountIdentityAuthenticationClaim": false,
                "cameraPixels": false
            })
            .to_string(),
        )
    }));
    match result {
        Ok(Ok(text)) => {
            error(output, text);
            0
        }
        Ok(Err(e)) => {
            error(output, format!("{e:#}"));
            -2
        }
        Err(_) => {
            error(output, "RingRTC createOffer panicked".into());
            -3
        }
    }
}

/// Same-process host ICE: offer/answer + candidate exchange; wait for Connected/Completed.
/// Not TURN, not RTP media proof, not a Signal call. agentResult stays false.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ringrtc_ohos_factory_ice_probe(
    factory: *mut Factory,
    output: *mut *mut c_char,
) -> i32 {
    if factory.is_null() || output.is_null() {
        return -1;
    }
    unsafe { *output = ptr::null_mut(); }
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let factory = unsafe { &mut *factory };
        let shared_a = Arc::new(Mutex::new(IceProbeShared::default()));
        let shared_b = Arc::new(Mutex::new(IceProbeShared::default()));

        let audio_a = factory.inner.create_outgoing_audio_track()?;
        let video_source_a = factory.inner.create_outgoing_video_source()?;
        let video_a = factory.inner.create_outgoing_video_track(&video_source_a)?;
        video_a.set_enabled(false);
        let mut observer_a = Box::new(IceObserver {
            label: "ohos-ice-a",
            shared: shared_a.clone(),
        });
        let pc_observer_a = PeerConnectionObserver::new(
            webrtc::ptr::Borrowed::from_ptr(&*observer_a),
            false,
            false,
            false,
        )?;
        // Keep the strong track owner: the source API maps its Option by
        // value, dropping that temporary before C++ AddRef borrows the track.
        let pc_a = factory.inner.create_peer_connection(
            pc_observer_a,
            RffiPeerConnectionKind::Direct,
            &AudioJitterBufferConfig::default(),
            5000,
            &[IceServer::none()],
            audio_a,
            Some(video_a.clone()),
        )?;

        // Exact start_outgoing_child precondition: asymmetric V4 has an
        // additional send-only video m-line, even when capture is disabled.
        anyhow::ensure!(pc_a.create_send_only_transceiver(), "Could not create source-required send-only transceiver");
        let csd = create_csd_observer(Some(true));
        pc_a.create_offer(&csd);
        let offer = csd.get_result()?;
        let offer_sdp = offer.to_sdp()?;
        // Source-matched SRTP negotiation for isolated component peers only.
        let call_config = CallConfig::default();
        let secret_a = StaticSecret::random_from_rng(&mut UnwrapErr(SysRng));
        let secret_b = StaticSecret::random_from_rng(&mut UnwrapErr(SysRng));
        let public_a = PublicKey::from(&secret_a);
        let public_b = PublicKey::from(&secret_b);
        let keys_a = negotiate_probe_srtp_keys(&secret_a, public_b.as_bytes(), b"ohos-component-caller", b"ohos-component-callee")?;
        let keys_b = negotiate_probe_srtp_keys(&secret_b, public_a.as_bytes(), b"ohos-component-caller", b"ohos-component-callee")?;
        anyhow::ensure!(keys_a.offer_key == keys_b.offer_key && keys_a.answer_key == keys_b.answer_key, "independent SRTP key agreement differs");
        let offer_v4 = offer.to_v4(public_a.as_bytes().to_vec(), &call_config, DataMode::Normal)?;
        let mut local_offer = crate::webrtc::sdp_observer::SessionDescription::offer_from_v4(
            &offer_v4, &call_config, true)?;
        local_offer.disable_dtls_and_set_srtp_key(&keys_a.offer_key)?;
        anyhow::ensure!(offer_sdp.contains("m=audio"), "offer missing m=audio");
        let ssd_local = create_ssd_observer();
        pc_a.set_local_description(&ssd_local, local_offer);
        ssd_local.get_result()?;

        let audio_b = factory.inner.create_outgoing_audio_track()?;
        let video_source_b = factory.inner.create_outgoing_video_source()?;
        let video_b = factory.inner.create_outgoing_video_track(&video_source_b)?;
        video_b.set_enabled(false);
        let mut observer_b = Box::new(IceObserver {
            label: "ohos-ice-b",
            shared: shared_b.clone(),
        });
        let pc_observer_b = PeerConnectionObserver::new(
            webrtc::ptr::Borrowed::from_ptr(&*observer_b),
            false,
            false,
            false,
        )?;
        let pc_b = factory.inner.create_peer_connection(
            pc_observer_b,
            RffiPeerConnectionKind::Direct,
            &AudioJitterBufferConfig::default(),
            5000,
            &[IceServer::none()],
            audio_b,
            Some(video_b.clone()),
        )?;

        let mut offer_again =
            crate::webrtc::sdp_observer::SessionDescription::offer_from_v4(&offer_v4, &call_config, false)?;
        offer_again.disable_dtls_and_set_srtp_key(&keys_b.offer_key)?;
        let ssd_remote = create_ssd_observer();
        pc_b.set_remote_description(&ssd_remote, offer_again);
        ssd_remote.get_result()?;

        let csd_answer = create_csd_observer(Some(true));
        pc_b.create_answer(&csd_answer);
        let answer = csd_answer.get_result()?;
        let answer_sdp = answer.to_sdp()?;
        let answer_v4 = answer.to_v4(public_b.as_bytes().to_vec(), &call_config, DataMode::Normal)?;
        let mut local_answer = crate::webrtc::sdp_observer::SessionDescription::answer_from_v4(
            &answer_v4, &call_config, true)?;
        local_answer.disable_dtls_and_set_srtp_key(&keys_b.answer_key)?;
        anyhow::ensure!(answer_sdp.contains("m=audio"), "answer missing m=audio");
        let ssd_answer_local = create_ssd_observer();
        pc_b.set_local_description(&ssd_answer_local, local_answer);
        ssd_answer_local.get_result()?;

        let mut answer_for_a =
            crate::webrtc::sdp_observer::SessionDescription::answer_from_v4(&answer_v4, &call_config, false)?;
        answer_for_a.disable_dtls_and_set_srtp_key(&keys_a.answer_key)?;
        let ssd_answer_remote = create_ssd_observer();
        pc_a.set_remote_description(&ssd_answer_remote, answer_for_a);
        ssd_answer_remote.get_result()?;

        // Trickle: exchange newly gathered host candidates until ICE connects or timeout.
        let deadline = Instant::now() + Duration::from_secs(15);
        let mut applied_a = 0usize;
        let mut applied_b = 0usize;
        while Instant::now() < deadline {
            let cand_a = shared_a.lock().map(|g| g.candidates.clone()).unwrap_or_default();
            let cand_b = shared_b.lock().map(|g| g.candidates.clone()).unwrap_or_default();
            while applied_a < cand_a.len() {
                pc_b.add_ice_candidate_from_sdp(&cand_a[applied_a])?;
                applied_a += 1;
            }
            while applied_b < cand_b.len() {
                pc_a.add_ice_candidate_from_sdp(&cand_b[applied_b])?;
                applied_b += 1;
            }
            let states_a = shared_a.lock().map(|g| g.states.clone()).unwrap_or_default();
            let states_b = shared_b.lock().map(|g| g.states.clone()).unwrap_or_default();
            let a_up = states_a.iter().any(|s| *s == "connected" || *s == "completed");
            let b_up = states_b.iter().any(|s| *s == "connected" || *s == "completed");
            if a_up && b_up {
                break;
            }
            thread::sleep(Duration::from_millis(50));
        }

        let states_a = shared_a.lock().map(|g| g.states.clone()).unwrap_or_default();
        let states_b = shared_b.lock().map(|g| g.states.clone()).unwrap_or_default();
        let cand_a_n = shared_a.lock().map(|g| g.candidates.len()).unwrap_or(0);
        let cand_b_n = shared_b.lock().map(|g| g.candidates.len()).unwrap_or(0);
        let ice_ok = states_a.iter().any(|s| *s == "connected" || *s == "completed")
            && states_b.iter().any(|s| *s == "connected" || *s == "completed");
        anyhow::ensure!(
            ice_ok,
            "ICE did not reach connected/completed on both PCs; a={:?} b={:?} candA={} candB={} appliedA={} appliedB={}",
            states_a,
            states_b,
            cand_a_n,
            cand_b_n,
            applied_a,
            applied_b
        );
        anyhow::ensure!(cand_a_n > 0 && cand_b_n > 0, "missing ICE candidates");

        drop(pc_a);
        drop(pc_b);
        drop(observer_a);
        drop(observer_b);

        Ok::<_, anyhow::Error>(
            serde_json::json!({
                "backend": factory.inner.audio_backend(),
                "localOfferAnswer": true,
                "iceConnected": true,
                "candidatesA": cand_a_n,
                "candidatesB": cand_b_n,
                "appliedA": applied_a,
                "appliedB": applied_b,
                "statesA": states_a,
                "statesB": states_b,
                "offerBytes": offer_sdp.len(),
                "answerBytes": answer_sdp.len(),
                "hasAudio": true,
                "hasVideo": true,
                "videoCapture": false,
                "videoFramesPushed": 0,
                "turn": false,
                "rtpMediaClaim": false,
                "agentResult": false,
                "productParityClaim": false,
                "simulation": false,
                "componentSrtpKeyAgreement": true,
                "localEphemeralKeysOnly": true,
                "accountIdentityAuthenticationClaim": false
            })
            .to_string(),
        )
    }));
    match result {
        Ok(Ok(text)) => {
            error(output, text);
            0
        }
        Ok(Err(e)) => {
            error(output, format!("{e:#}"));
            -2
        }
        Err(_) => {
            error(output, "RingRTC ICE probe panicked".into());
            -3
        }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ringrtc_ohos_factory_destroy(factory: *mut Factory) {
    if !factory.is_null() {
        unsafe { drop(Box::from_raw(factory)); }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn ringrtc_ohos_string_free(text: *mut c_char) {
    if !text.is_null() {
        unsafe { drop(CString::from_raw(text)); }
    }
}
