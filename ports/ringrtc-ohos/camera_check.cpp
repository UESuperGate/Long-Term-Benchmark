// SPDX-License-Identifier: AGPL-3.0-only
// Real OH Camera manager/device open probe. Preview/video surfaces need XComponent; not claimed here.
#include <ohcamera/camera.h>
#include <ohcamera/camera_input.h>
#include <ohcamera/camera_manager.h>
#include <string>

std::string ohcamera_device_check() {
  Camera_Manager *manager = nullptr;
  Camera_ErrorCode code = OH_Camera_GetCameraManager(&manager);
  if (code != CAMERA_OK || !manager) return "FAIL camera manager code="+std::to_string(code);
  Camera_Device *cameras = nullptr;
  uint32_t size = 0;
  code = OH_CameraManager_GetSupportedCameras(manager, &cameras, &size);
  if (code != CAMERA_OK) {
    OH_Camera_DeleteCameraManager(manager);
    return "FAIL get cameras code="+std::to_string(code);
  }
  if (!size || !cameras) {
    OH_CameraManager_DeleteSupportedCameras(manager, cameras, size);
    OH_Camera_DeleteCameraManager(manager);
    return "FAIL no cameras size="+std::to_string(size);
  }
  Camera_Input *input = nullptr;
  code = OH_CameraManager_CreateCameraInput(manager, &cameras[0], &input);
  if (code != CAMERA_OK || !input) {
    OH_CameraManager_DeleteSupportedCameras(manager, cameras, size);
    OH_Camera_DeleteCameraManager(manager);
    return "FAIL create input code="+std::to_string(code);
  }
  code = OH_CameraInput_Open(input);
  if (code != CAMERA_OK) {
    OH_CameraInput_Release(input);
    OH_CameraManager_DeleteSupportedCameras(manager, cameras, size);
    OH_Camera_DeleteCameraManager(manager);
    return "FAIL open camera code="+std::to_string(code)+" devices="+std::to_string(size);
  }
  Camera_OutputCapability *capability = nullptr;
  code = OH_CameraManager_GetSupportedCameraOutputCapability(manager, &cameras[0], &capability);
  uint32_t previewProfiles = 0, videoProfiles = 0, photoProfiles = 0;
  if (code == CAMERA_OK && capability) {
    previewProfiles = capability->previewProfilesSize;
    videoProfiles = capability->videoProfilesSize;
    photoProfiles = capability->photoProfilesSize;
    OH_CameraManager_DeleteSupportedCameraOutputCapability(manager, capability);
  }
  OH_CameraInput_Close(input);
  OH_CameraInput_Release(input);
  int position = static_cast<int>(cameras[0].cameraPosition);
  int type = static_cast<int>(cameras[0].cameraType);
  OH_CameraManager_DeleteSupportedCameras(manager, cameras, size);
  OH_Camera_DeleteCameraManager(manager);
  return "PASS OHCamera devices="+std::to_string(size)
    +" position="+std::to_string(position)
    +" type="+std::to_string(type)
    +" previewProfiles="+std::to_string(previewProfiles)
    +" videoProfiles="+std::to_string(videoProfiles)
    +" photoProfiles="+std::to_string(photoProfiles)
    +" open-close";
}
