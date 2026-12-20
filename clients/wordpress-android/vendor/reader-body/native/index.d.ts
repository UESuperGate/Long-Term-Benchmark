export interface ReaderBidiResult {rtlOrMixed:boolean;direction:number;icuVersion:string;}
interface ReaderBidi {analyze(html:string):ReaderBidiResult;}
declare const readerBidi:ReaderBidi;
export default readerBidi;
