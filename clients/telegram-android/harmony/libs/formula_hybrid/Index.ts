export enum LatexMathColorFormat {
  ARGB_8888 = 0,
  RGBA_8888 = 1,
  COLOR_FORMAT_BGRA_8888 = 2
}

export enum TeXResultCode {
  Success = 0,
  OK = 0,
  ERROR = 1
}

export interface TeXParseResult {
  resultCode: number;
  width: number;
  height: number;
  imageBytes: ArrayBuffer;
  image: ArrayBuffer;
}

export async function latexStringToImageWithError(
  _latex: string,
  _textSize: number,
  _color: number,
  _colorFormat?: LatexMathColorFormat,
  _background?: number | boolean
): Promise<TeXParseResult> {
  return {
    resultCode: TeXResultCode.ERROR,
    width: 0,
    height: 0,
    imageBytes: new ArrayBuffer(0),
    image: new ArrayBuffer(0)
  };
}
