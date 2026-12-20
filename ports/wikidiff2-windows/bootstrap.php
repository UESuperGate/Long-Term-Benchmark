<?php
// Private Windows MediaWiki host adapter. The actual algorithm and JSON formatter
// are the pinned, unmodified wikidiff2 sources, compiled as a separate process.
if (!function_exists('wikidiff2_inline_json_diff')) {
    function wikidiff2_inline_json_diff(string $before, string $after, int $context): string {
        if (strlen($before)>16*1024*1024 || strlen($after)>16*1024*1024 || $context<0 || $context>1000) {
            throw new RuntimeException('Diff input exceeds the Windows adapter limit');
        }
        $runtime=dirname(__DIR__,2).'/_sources/wikidiff2-windows-runtime-v3';
        $environment=getenv();
        $environment['LIBTHAI_DICTDIR']=$runtime.'/mingw64/share/libthai';
        $process=proc_open([$runtime.'/wikidiff2-json.exe',(string)$context],
            [0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes,$runtime,$environment,['bypass_shell'=>true]);
        if (!is_resource($process)) throw new RuntimeException('Could not start wikidiff2');
        $payload=pack('V',strlen($before)).$before.pack('V',strlen($after)).$after;
        $offset=0;
        while ($offset<strlen($payload)) {
            $written=fwrite($pipes[0],substr($payload,$offset));
            if ($written===false || $written===0) { fclose($pipes[0]);proc_terminate($process);throw new RuntimeException('Could not send diff input'); }
            $offset+=$written;
        }
        fclose($pipes[0]);$result=stream_get_contents($pipes[1]);fclose($pipes[1]);
        $error=stream_get_contents($pipes[2]);fclose($pipes[2]);$status=proc_close($process);
        if ($status!==0 || $result===false) throw new RuntimeException('wikidiff2 failed: '.$status.' '.substr($error,0,300));
        json_decode($result,true,512,JSON_THROW_ON_ERROR);
        return $result;
    }
}
