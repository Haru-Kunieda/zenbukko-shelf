# Included Whisper binary

Source: https://github.com/ggml-org/whisper.cpp/tree/080bbbe85230f624f0b52127f1ae1218247989f9
License: MIT (see WHISPER-LICENSE).

Build on macOS with CMake and Apple clang:
```sh
cmake -S whisper.cpp -B build-macos \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DBUILD_SHARED_LIBS=OFF \
  -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON \
  -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON \
  -DGGML_OPENMP=OFF -DGGML_NATIVE=OFF
cmake --build build-macos --config Release --target whisper-cli
```
The distributed binary uses only system dynamic libraries; build paths were mapped to relative names with compiler file-prefix-map flags. Models are downloaded separately and checked by Zenbukko.
