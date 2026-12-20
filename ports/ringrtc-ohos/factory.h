/* SPDX-License-Identifier: AGPL-3.0-only */
#pragma once
#ifdef __cplusplus
extern "C" {
#endif
typedef struct RingRtcOhosFactory RingRtcOhosFactory;
/* Each handle belongs to its creating thread; serialize all calls there.
 * Creation always uses real OHAudio. Errors and JSON are owned strings. */
RingRtcOhosFactory *ringrtc_ohos_factory_create(char **error);
int ringrtc_ohos_factory_devices(RingRtcOhosFactory *, char **json_or_error);
/* Real PeerConnection createOffer + same-process offer/answer. Not a Signal call. */
int ringrtc_ohos_factory_create_offer(RingRtcOhosFactory *, char **json_or_error);
/* Same with outgoing video track + post-local synthetic I420 frames. Not OH Camera. */
int ringrtc_ohos_factory_create_video_offer(RingRtcOhosFactory *, char **json_or_error);
/* Same-process host ICE candidate exchange; not TURN/RTP/Signal call. */
int ringrtc_ohos_factory_ice_probe(RingRtcOhosFactory *, char **json_or_error);
void ringrtc_ohos_factory_destroy(RingRtcOhosFactory *);
void ringrtc_ohos_string_free(char *);
#ifdef __cplusplus
}
#endif
