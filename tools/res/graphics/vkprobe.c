// vkprobe — Vulkan enumerates the host's GPU through the loader and an ICD manifest.
//
// A Vulkan driver's user space opens its private libraries by bare name
// (libnvidia-eglcore, libnvidia-glvkspirv), so a manifest alone gives a device only
// where the runtime's loader serves the driver's directory (the loader's cache of the
// home's glibc payload; openxlings/xim-pkgindex#1152). Without that, vkCreateInstance
// answers VK_ERROR_INCOMPATIBLE_DRIVER (-9).
//
// Prints one KEY=VALUE per line:
//   DEVICES=<n> (result <r>) / DEVICE=<name> vendor=0x<id> type=<t>
//   RESULT=ok|fail:<why>
// Build: cc vkprobe.c -I<vulkan-headers>/include -ldl; run with VK_DRIVER_FILES=<manifest>.
#include <vulkan/vulkan.h>
#include <dlfcn.h>
#include <stdio.h>
int main(void) {
    void *h = dlopen("libvulkan.so.1", RTLD_NOW);
    if (!h) { printf("RESULT=fail:%s\n", dlerror()); return 3; }
    PFN_vkCreateInstance create = (PFN_vkCreateInstance)dlsym(h, "vkCreateInstance");
    PFN_vkEnumeratePhysicalDevices enumerate = (PFN_vkEnumeratePhysicalDevices)dlsym(h, "vkEnumeratePhysicalDevices");
    PFN_vkGetPhysicalDeviceProperties props = (PFN_vkGetPhysicalDeviceProperties)dlsym(h, "vkGetPhysicalDeviceProperties");
    VkApplicationInfo app = { .sType = VK_STRUCTURE_TYPE_APPLICATION_INFO, .apiVersion = VK_API_VERSION_1_1 };
    VkInstanceCreateInfo ci = { .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO, .pApplicationInfo = &app };
    VkInstance inst; VkResult r = create(&ci, NULL, &inst);
    if (r != VK_SUCCESS) { printf("RESULT=fail:vkCreateInstance=%d\n", r); return 4; }
    uint32_t n = 8; VkPhysicalDevice dev[8]; r = enumerate(inst, &n, dev);
    printf("DEVICES=%u (result %d)\n", n, r);
    for (uint32_t i = 0; i < n; i++) { VkPhysicalDeviceProperties p; props(dev[i], &p); printf("DEVICE=%s vendor=0x%x type=%d\n", p.deviceName, p.vendorID, p.deviceType); }
    printf("RESULT=%s\n", n ? "ok" : "fail:no-device");
    return n ? 0 : 6;
}
