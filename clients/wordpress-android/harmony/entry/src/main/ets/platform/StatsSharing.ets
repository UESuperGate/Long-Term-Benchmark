import common from '@ohos.app.ability.common';
import { systemShare } from '@kit.ShareKit';
import { StatsLatestPostShare } from '../core/StatsLatestPost';

export async function shareStatsPost(context:common.UIAbilityContext,request:StatsLatestPostShare):Promise<void> {
  try {
    const data=new systemShare.SharedData({utd:'general.plain-text',content:request.text,title:request.subject});
    const controller=new systemShare.ShareController(data);
    // Show the native chooser. Selecting a receiver remains the user's action.
    await controller.show(context,{});
  }catch(error){throw new Error('Could not open sharing. Please try again.');}
}
