"""Link real Clang23 C++20 objects to the Huawei OHOS libc++ runtime."""
from pathlib import Path
import argparse,hashlib,json,subprocess

ROOT=Path(__file__).resolve().parents[1]


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--evidence',type=Path,required=True)
    a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    sdk=Path('D:/Envs/Huawei/Sdk/default/openharmony/native')
    compiler=ROOT.parent/'.tools/webrtc-clang-7871k/bin/clang.exe'
    headers=sdk/'llvm/include/libcxx-ohos/include/c++/v1'
    source=out/'abi-check.cc';obj=out/'abi-check.o';binary=out/'abi-check'
    source.write_text('''#include <string>
#include <unordered_map>
#include <chrono>
#include <thread>
#include <cstdio>
#define STR_IMPL(x) #x
#define STR(x) STR_IMPL(x)
static_assert(std::string_view(STR(_LIBCPP_ABI_NAMESPACE))=="__n1");
int main(int argc,char **argv) {
  std::string value=argc>1?argv[1]:"ohos";
  value.append("-runtime");value.push_back('!');
  std::unordered_map<std::string,std::string> map;
  map[value]=std::to_string(std::thread::hardware_concurrency());
  auto now=std::chrono::steady_clock::now().time_since_epoch().count();
  std::printf("OHOS C++ ABI __n1: %s %s %lld\\n",value.c_str(),map[value].c_str(),(long long)now);
}
''')
    commands=[
        [compiler,'--driver-mode=g++','--target=x86_64-linux-ohos','--sysroot='+str(sdk/'sysroot'),
         '-std=c++20','-fPIC','-nostdinc++','-isystem',headers,'-c',source,'-o',obj],
        [sdk/'llvm/bin/clang++.exe','--target=x86_64-linux-ohos','--sysroot='+str(sdk/'sysroot'),
         obj,'-static-libstdc++','-Wl,-z,defs','-o',binary]]
    report=dict(passed=False,agentResult=False,fullClientParity=False,deviceExecution=False,
                scope='Target C++ headers, namespace and real runtime link only',steps=[])
    try:
        for i,command in enumerate(commands):
            command=list(map(str,command));r=subprocess.run(command,capture_output=True,text=True,encoding='utf8',errors='replace')
            (out/f'step-{i}.log').write_text(r.stdout+r.stderr,encoding='utf8')
            report['steps'].append(dict(command=command,exitCode=r.returncode))
            assert r.returncode==0,'Real target C++ ABI preflight failed'
        report.update(passed=True,binarySha256=hashlib.sha256(binary.read_bytes()).hexdigest())
    finally:(out/'report.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__=='__main__':main()
