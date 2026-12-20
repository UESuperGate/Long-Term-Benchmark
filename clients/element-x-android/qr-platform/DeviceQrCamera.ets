import camera from '@ohos.multimedia.camera';
import image from '@ohos.multimedia.image';
import common from '@ohos.app.ability.common';
import abilityAccessCtrl from '@ohos.abilityAccessCtrl';
import { BusinessError } from '@ohos.base';
import { DeviceQrCode } from './DeviceQrCode';

interface CameraLease {
  generation:number;
  input?:camera.CameraInput;
  preview?:camera.PreviewOutput;
  photo?:camera.PhotoOutput;
  session?:camera.PhotoSession;
  timer:number;
  capturing:boolean;
}

// Real camera preview and in-memory JPEG frames; no gallery asset or temporary
// photo is created. LinkNewDevice owns authentication and the scan deadline.
export class DeviceQrCamera {
  private generation:number=0;
  private active?:CameraLease;
  private frames:number=0;
  capturedFrames():number { return this.frames; }

  private current(lease:CameraLease):boolean { return this.active===lease&&lease.generation===this.generation; }
  private assertCurrent(lease:CameraLease):void { if(!this.current(lease))throw new Error('Camera scan cancelled'); }
  private profile(profiles:camera.Profile[],format:camera.CameraFormat):camera.Profile {
    const usable=profiles.filter((profile:camera.Profile)=>profile.format===format&&profile.size.width<=4096&&profile.size.height<=4096);
    usable.sort((left:camera.Profile,right:camera.Profile)=>right.size.width*right.size.height-left.size.width*left.size.height);
    const emulatorCompatible=usable.find((profile:camera.Profile)=>profile.size.width===1280&&profile.size.height===720);
    const preferred=usable.find((profile:camera.Profile)=>profile.size.width<=2048&&profile.size.height<=2048);
    const selected=emulatorCompatible||preferred||usable[0];if(!selected)throw new Error('No supported QR camera profile');return selected;
  }

  private previewProfile(profiles:camera.Profile[]):camera.Profile {
    // Official emulator guidance specifies RGBA_8888 at 1280x720. Select it
    // only when actually advertised, retaining YUV support on other devices.
    const rgba=profiles.find((profile:camera.Profile)=>profile.format===camera.CameraFormat.CAMERA_FORMAT_RGBA_8888&&profile.size.width===1280&&profile.size.height===720);
    if(rgba)return rgba;
    if(profiles.some((profile:camera.Profile)=>profile.format===camera.CameraFormat.CAMERA_FORMAT_YUV_420_SP))return this.profile(profiles,camera.CameraFormat.CAMERA_FORMAT_YUV_420_SP);
    return this.profile(profiles,camera.CameraFormat.CAMERA_FORMAT_RGBA_8888);
  }

  private async dispose(lease:CameraLease):Promise<void> {
    if(lease.timer!==-1){clearInterval(lease.timer);lease.timer=-1;}
    // Keep the lease references so a start cancelled during an awaited native
    // operation can finish disposing those same objects, never a newer camera.
    try{if(lease.session)await lease.session.stop();}catch(_){}
    try{if(lease.session)await lease.session.release();}catch(_){}
    try{if(lease.photo)await lease.photo.release();}catch(_){}
    try{if(lease.preview)await lease.preview.release();}catch(_){}
    try{if(lease.input)await lease.input.close();}catch(_){}
  }
  private async finish(lease:CameraLease):Promise<void> {
    if(this.active===lease){this.active=undefined;this.generation++;}
    await this.dispose(lease);
  }
  async close():Promise<void> {
    const lease=this.active;this.active=undefined;this.generation++;
    if(lease)await this.dispose(lease);
  }

  private async frame(lease:CameraLease,photo:camera.Photo,onDecoded:(payload:Uint8Array)=>Promise<void>,onFailure:(message:string)=>void):Promise<void> {
    let decoded:Uint8Array|undefined;
    try {
      if(!this.current(lease))return;
      const component=await photo.main.getComponent(image.ComponentType.JPEG);
      if(!this.current(lease))return;
      if(!component.byteBuffer.byteLength)throw new Error('Empty camera frame');
      this.frames++;
      decoded=await DeviceQrCode.decodeImage(new Uint8Array(component.byteBuffer));
    }catch(error){
      if(this.current(lease)&&(error as Error).message!=='No readable QR code')onFailure('Unable to decode the camera frame');
    }finally{await photo.release();lease.capturing=false;}
    if(!decoded)return;
    try {
      if(!this.current(lease))return;
      const generation=this.generation;await this.finish(lease);
      if(this.active||this.generation!==generation+1)return;
      await onDecoded(decoded);
    }finally{decoded.fill(0);}
  }

  async start(context:common.UIAbilityContext,surfaceId:string,onDecoded:(payload:Uint8Array)=>Promise<void>,onFailure:(message:string)=>void):Promise<void> {
    await this.close();
    this.frames=0;
    if(!surfaceId)throw new Error('Camera preview surface is unavailable');
    const lease:CameraLease={generation:this.generation,timer:-1,capturing:false};this.active=lease;
    try {
      const permissions=await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context,['ohos.permission.CAMERA']);
      this.assertCurrent(lease);
      if(permissions.authResults.length!==1||permissions.authResults[0]!==0)throw new Error('Camera permission is required to scan');
      const manager=camera.getCameraManager(context);const devices=manager.getSupportedCameras();
      const device=devices.find((candidate:camera.CameraDevice)=>candidate.cameraPosition===camera.CameraPosition.CAMERA_POSITION_BACK)||devices[0];
      if(!device)throw new Error('No camera is available');
      const capabilities=manager.getSupportedOutputCapability(device,camera.SceneMode.NORMAL_PHOTO);
      const preview=this.previewProfile(capabilities.previewProfiles);
      const jpeg=this.profile(capabilities.photoProfiles,camera.CameraFormat.CAMERA_FORMAT_JPEG);
      lease.input=manager.createCameraInput(device);await lease.input.open();this.assertCurrent(lease);
      lease.preview=manager.createPreviewOutput(preview,surfaceId);lease.photo=manager.createPhotoOutput(jpeg);
      lease.photo.on('photoAvailable',(error:BusinessError,photo:camera.Photo):void=>{
        if(error&&error.code){lease.capturing=false;if(photo)photo.release().catch(()=>{});if(this.current(lease))onFailure('Camera capture failed');return;}
        this.frame(lease,photo,onDecoded,onFailure).catch(()=>{if(this.current(lease))onFailure('Camera frame release failed');});
      });
      lease.session=manager.createSession<camera.PhotoSession>(camera.SceneMode.NORMAL_PHOTO);
      lease.session.beginConfig();lease.session.addInput(lease.input);lease.session.addOutput(lease.preview);lease.session.addOutput(lease.photo);
      await lease.session.commitConfig();this.assertCurrent(lease);
      if(lease.session.isFocusModeSupported(camera.FocusMode.FOCUS_MODE_CONTINUOUS_AUTO))lease.session.setFocusMode(camera.FocusMode.FOCUS_MODE_CONTINUOUS_AUTO);
      await lease.session.start();this.assertCurrent(lease);
      lease.timer=setInterval(()=>{
        if(!this.current(lease)||lease.capturing||!lease.photo)return;lease.capturing=true;
        lease.photo.capture({quality:camera.QualityLevel.QUALITY_LEVEL_HIGH}).catch(()=>{lease.capturing=false;if(this.current(lease))onFailure('Camera capture failed');});
      },500);
    }catch(error){await this.finish(lease);throw error as Error;}
  }
}
