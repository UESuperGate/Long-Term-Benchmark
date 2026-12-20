import common from '@ohos.app.ability.common';

export const placesMapOrigin = 'https://wikipedia-places.local/';
export const placesMapUrl = placesMapOrigin + 'index.html';
const contentTypes: Record<string, string> = {
  'index.html': 'text/html',
  'maplibre-gl.js': 'text/javascript',
  'places.js': 'text/javascript',
  'maplibre-gl.css': 'text/css',
  'mapstyle.json': 'application/json',
  'mapstyle-dark.json': 'application/json',
  'openfreemap-light.json': 'application/json',
  'openfreemap-dark.json': 'application/json'
};

export function placesMapResource(context: common.UIAbilityContext, url: string): WebResourceResponse {
  const response = new WebResourceResponse();
  response.setResponseIsReady(true);
  const path = url.slice(placesMapOrigin.length).split('?')[0];
  const mime = url.startsWith(placesMapOrigin) ? contentTypes[path] : undefined;
  if (typeof mime !== 'string') {
    response.setResponseData('');
    response.setResponseCode(403);
    response.setReasonMessage('Blocked');
    return response;
  }
  try {
    const data = context.resourceManager.getRawFileContentSync('places/' + path);
    response.setResponseData(data.buffer as ArrayBuffer);
    response.setResponseMimeType(mime);
    response.setResponseEncoding('UTF-8');
    response.setResponseCode(200);
    response.setReasonMessage('OK');
  } catch (_) {
    response.setResponseData('');
    response.setResponseCode(404);
    response.setReasonMessage('Missing map resource');
  }
  return response;
}
