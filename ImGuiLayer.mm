#import "ImGuiLayer.h"
#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <vector>
#import <string>
#import "imgui.h"
#import "imgui_impl_metal.h"

struct CheatState {
    bool unlimitedGold, unlockWeapons, godMode, oneHitKill, noCooldown, fastMove;
    int goldValue;
};
extern CheatState g_cheat;
extern std::vector<std::string> g_dumpLines;
extern std::string g_status;
extern void runDump();

@interface OverlayWindow : UIWindow
@property (nonatomic, assign) CGRect menuRect;
@end

@implementation OverlayWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (CGRectContainsPoint(self.menuRect, point)) return [super hitTest:point withEvent:event];
    return nil;
}
@end

@interface ImGuiLayer ()
@property (nonatomic, strong) OverlayWindow *win;
@property (nonatomic, strong) CAMetalLayer *layer;
@property (nonatomic, strong) id<MTLDevice> dev;
@property (nonatomic, strong) id<MTLCommandQueue> queue;
@property (nonatomic, strong) CADisplayLink *link;
@end

@implementation ImGuiLayer

+ (instancetype)shared {
    static ImGuiLayer *i;
    static dispatch_once_t t;
    dispatch_once(&t, ^{ i = [ImGuiLayer new]; });
    return i;
}

- (void)start {
    self.dev = MTLCreateSystemDefaultDevice();
    self.queue = [self.dev newCommandQueue];

    self.win = [[OverlayWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.win.windowLevel = UIWindowLevelAlert + 1;
    self.win.opaque = NO;
    self.win.backgroundColor = UIColor.clearColor;
    self.win.rootViewController = [UIViewController new];
    self.win.rootViewController.view.opaque = NO;
    self.win.rootViewController.view.backgroundColor = UIColor.clearColor;
    self.win.rootViewController.view.layer.backgroundColor = UIColor.clearColor.CGColor;
    self.win.menuRect = CGRectMake(20, 80, 280, 400);
    self.win.hidden = NO;

    self.layer = [CAMetalLayer layer];
    self.layer.device = self.dev;
    self.layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    self.layer.opaque = NO;
    self.layer.backgroundColor = UIColor.clearColor.CGColor;
    self.layer.framebufferOnly = NO;
    self.layer.presentsWithTransaction = NO;
    self.layer.frame = self.win.bounds;
    [self.win.rootViewController.view.layer addSublayer:self.layer];

    IMGUI_CHECKVERSION();
    ImGui::CreateContext();
    ImGui::GetIO().DisplaySize = ImVec2(self.win.bounds.size.width,
                                        self.win.bounds.size.height);
    ImGui::GetIO().Fonts->AddFontDefault();
    ImGui_ImplMetal_Init(self.dev);

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(onPan:)];
    pan.cancelsTouchesInView = NO;
    pan.maximumNumberOfTouches = 1;
    [self.win addGestureRecognizer:pan];

    self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick)];
    [self.link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)onPan:(UIPanGestureRecognizer*)g {
    CGPoint p = [g locationInView:self.win];
    ImGuiIO &io = ImGui::GetIO();
    io.MousePos = ImVec2(p.x, p.y);
    if (g.state == UIGestureRecognizerStateBegan ||
        g.state == UIGestureRecognizerStateChanged) {
        io.MouseDown[0] = true;
    } else if (g.state == UIGestureRecognizerStateEnded ||
               g.state == UIGestureRecognizerStateCancelled) {
        io.MouseDown[0] = false;
    }
}

- (void)tick {
    @autoreleasepool {
        id<CAMetalDrawable> d = [self.layer nextDrawable];
        if (!d) return;

        MTLRenderPassDescriptor *desc = [MTLRenderPassDescriptor new];
        desc.colorAttachments[0].texture = d.texture;
        desc.colorAttachments[0].loadAction = MTLLoadActionClear;
        desc.colorAttachments[0].storeAction = MTLStoreActionStore;
        desc.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);

        id<MTLCommandBuffer> cmd = [self.queue commandBuffer];
        id<MTLRenderCommandEncoder> enc =
            [cmd renderCommandEncoderWithDescriptor:desc];

        ImGui_ImplMetal_NewFrame(desc);
        ImGui::NewFrame();

        ImGui::SetNextWindowSize(ImVec2(280, 400), ImGuiCond_FirstUseEver);
        ImGui::Begin("Supreme Menu");
        ImVec2 wpos = ImGui::GetWindowPos();
        ImVec2 wsize = ImGui::GetWindowSize();
        self.win.menuRect = CGRectMake(wpos.x - 10, wpos.y - 10,
                                       wsize.x + 20, wsize.y + 20);

        ImGui::Text("Status: %s", g_status.c_str());
        ImGui::Separator();
        ImGui::Checkbox("Unlimited Gold",     &g_cheat.unlimitedGold);
        ImGui::InputInt("Gold Value",         &g_cheat.goldValue);
        ImGui::Checkbox("Unlock All Weapons", &g_cheat.unlockWeapons);
        ImGui::Checkbox("God Mode",           &g_cheat.godMode);
        ImGui::Checkbox("One Hit Kill",       &g_cheat.oneHitKill);
        ImGui::Checkbox("No Cooldown",        &g_cheat.noCooldown);
        ImGui::Checkbox("Fast Move",          &g_cheat.fastMove);
        ImGui::Separator();
        if (ImGui::Button("Dump il2cpp")) runDump();
        if (ImGui::Button("Hide Menu")) self.win.hidden = YES;
        ImGui::End();

        if (!g_dumpLines.empty()) {
            ImGui::SetNextWindowSize(ImVec2(400, 300), ImGuiCond_FirstUseEver);
            ImGui::Begin("Dump");
            for (auto &s : g_dumpLines) ImGui::TextUnformatted(s.c_str());
            ImGui::End();
        }

        ImGui::Render();
        ImGui_ImplMetal_RenderDrawData(ImGui::GetDrawData(), cmd, enc);
        [enc endEncoding];
        [cmd presentDrawable:d];
        [cmd commit];
    }
}
@end
