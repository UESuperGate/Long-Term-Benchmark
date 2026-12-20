// Raw byte QR symbols without an ECI text-encoding marker. In particular, the
// SDK's C1 bytes (0x80..0x9f) must not be rejected or converted to Unicode text.
#pragma once
#include "qrcodegen.hpp"
#include "ReadBarcode.h"
#include "ReaderOptions.h"
#include "ImageView.h"
#include <cstdint>
#include <stdexcept>
#include <vector>

namespace ElementQr {
inline std::vector<uint8_t> encode(const std::vector<uint8_t>& bytes,int side){
    if(bytes.empty()||bytes.size()>4096||side<128||side>1024)throw std::runtime_error("Invalid QR encoding size");
    auto symbol=qrcodegen::QrCode::encodeSegments({qrcodegen::QrSegment::makeBytes(bytes)},qrcodegen::QrCode::Ecc::LOW,1,40,-1,false);
    const int modules=symbol.getSize(),scale=side/(modules+8),offset=(side-modules*scale)/2;
    if(scale<1)throw std::runtime_error("QR content does not fit the requested image");
    std::vector<uint8_t> pixels(size_t(side)*side*4,255);
    for(int y=0;y<side;y++)for(int x=0;x<side;x++){
        bool black=x>=offset&&y>=offset&&x<offset+modules*scale&&y<offset+modules*scale&&symbol.getModule((x-offset)/scale,(y-offset)/scale);
        size_t index=(size_t(y)*side+x)*4;pixels[index]=pixels[index+1]=pixels[index+2]=black?0:255;
    }
    return pixels;
}
inline std::vector<uint8_t> decode(const std::vector<uint8_t>& pixels,int width,int height){
    if(width<1||height<1||width>4096||height>4096||pixels.size()!=size_t(width)*height*4)throw std::runtime_error("RGBA image size does not match dimensions");
    auto result=ZXing::ReadBarcode(ZXing::ImageView(pixels.data(),width,height,ZXing::ImageFormat::RGBA),ZXing::ReaderOptions().setFormats(ZXing::BarcodeFormat::QRCode).setTryHarder(true).setTryRotate(true).setTryInvert(true));
    if(!result.isValid())throw std::runtime_error("No readable QR code");
    const auto &raw=result.bytes();if(raw.empty()||raw.size()>4096)throw std::runtime_error("Invalid decoded QR payload size");
    return {raw.begin(),raw.end()};
}
}
