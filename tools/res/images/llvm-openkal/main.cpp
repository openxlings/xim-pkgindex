// The program is LLVM's own (llvm/tools/llvm-driver), one of the objects the link is given. Called where code was
// written at run time, which an image does not do.
extern "C" void __clear_cache(void*, void*) {}
