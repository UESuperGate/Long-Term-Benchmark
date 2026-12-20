// Windows process adapter for unmodified wikidiff2 1.14.1 (GPL-2.0-or-later).
#include "Wikidiff2.h"
#include "InlineJSONFormatter.h"
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <fcntl.h>
#include <io.h>

static std::string readText() {
  uint32_t length=0;
  if(!std::cin.read(reinterpret_cast<char*>(&length),sizeof(length))||length>16*1024*1024)throw std::runtime_error("Invalid input length");
  std::string value(length,'\0');
  if(!std::cin.read(&value[0],length))throw std::runtime_error("Incomplete input");
  return value;
}
int main(int argc,char **argv) {
  try {
    _setmode(_fileno(stdin),_O_BINARY);_setmode(_fileno(stdout),_O_BINARY);
    const auto left=readText(),right=readText();int context=argc>1?std::stoi(argv[1]):2;
    if(context<0||context>1000)throw std::runtime_error("Invalid context");
    wikidiff2::Wikidiff2::Config config{context,0.2,0.4,100,40000000,1,0.1,0.6};
    wikidiff2::Wikidiff2 diff(config);wikidiff2::InlineJSONFormatter formatter;
    diff.addFormatter(formatter);diff.execute(left,right);std::cout<<formatter.getResult().str();
    return std::cout.good()?0:2;
  }catch(const std::exception &error){std::cerr<<error.what();return 1;}
}
