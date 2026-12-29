#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#import <AVFAudio/AVFAudio.h>
#import <QuartzCore/CAMetalLayer.h>
#include "husk-tl-sdl.h"
#include "husk-tl-ld.h"
#include "husk-tl-audio.h"
#include <stdarg.h>

void tl_log_line(const char *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    flockfile(stderr);
    vfprintf(stderr, fmt, args);
    fputc('\n', stderr);
    funlockfile(stderr);
    va_end(args);
}
const char *husk_native_loaded_apk(void) { return NULL; }

@interface Surface : UIView
@end
@implementation Surface
+ (Class)layerClass { return CAMetalLayer.class; }
- (void)send:(NSSet<UITouch *> *)touches phase:(int)phase {
    for (UITouch *touch in touches) {
        CGPoint p = [touch locationInView:self];
        tl_sdl_touch(phase, 0, p.x*self.contentScaleFactor, p.y*self.contentScaleFactor);
    }
}
- (void)touchesBegan:(NSSet *)t withEvent:(UIEvent *)e { [self send:t phase:0]; }
- (void)touchesMoved:(NSSet *)t withEvent:(UIEvent *)e { [self send:t phase:1]; }
- (void)touchesEnded:(NSSet *)t withEvent:(UIEvent *)e { [self send:t phase:2]; }
- (void)touchesCancelled:(NSSet *)t withEvent:(UIEvent *)e { [self send:t phase:3]; }
@end
@interface Player : UIViewController
@end
@implementation Player {
    BOOL _started;
    Surface *_surface;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    _surface = [Surface new];
    [self.view addSubview:_surface];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect bounds = UIEdgeInsetsInsetRect(self.view.bounds,self.view.safeAreaInsets);
    if (bounds.size.width <= 0 || bounds.size.height <= 0) return;
    _surface.frame = bounds;
    _surface.contentScaleFactor = 2;
    CAMetalLayer *layer = (CAMetalLayer *)_surface.layer;
    layer.drawableSize = CGSizeMake(bounds.size.width*2,bounds.size.height*2);
    if (_started || !self.view.window) return;
    _started = YES;
    layer.device = MTLCreateSystemDefaultDevice();
    CGSize pixels = layer.drawableSize;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0), ^{
        NSBundle *bundle = NSBundle.mainBundle;
        NSString *frameworks = bundle.privateFrameworksPath;
        NSString *angle = [frameworks stringByAppendingPathComponent:@"libANGLE-shared.dylib"];
        NSURL *docs = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
        NSURL *saves = [docs URLByAppendingPathComponent:@"GameData" isDirectory:YES];
        [NSFileManager.defaultManager createDirectoryAtURL:saves withIntermediateDirectories:YES attributes:nil error:NULL];
        freopen([docs URLByAppendingPathComponent:@"player.log"].fileSystemRepresentation, "w", stderr);
        setvbuf(stderr,NULL,_IONBF,0);
        setenv("TL_NO_XMEM","1",1);
        tl_ld_set_aot_dir(frameworks.fileSystemRepresentation);
        AVAudioSession *audio = AVAudioSession.sharedInstance;
        tl_log_line("audio session: %s", audio.category.UTF8String);
        tl_audio_install();
        tl_ga_config config = {.apk_path=[bundle pathForResource:@"base" ofType:@"apk"].fileSystemRepresentation,
            .data_dir=saves.fileSystemRepresentation, .package_name="edu.cornell.gdiac.underhand",
            .width=(int)pixels.width,.height=(int)pixels.height,.angle_egl=angle.fileSystemRepresentation,
            .angle_gles=angle.fileSystemRepresentation,.metal_layer=(__bridge void *)layer};
        if (!tl_sdl_start(&config,NULL) || !tl_sdl_run()) {
            tl_log_line("Player failed to start");
        }
    });
}
- (BOOL)prefersStatusBarHidden { return YES; }
@end
@interface App : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@end
@implementation App
- (void)activateAudio {
    AVAudioSession *session = AVAudioSession.sharedInstance;
    NSError *error = nil;
    if (![session setCategory:AVAudioSessionCategoryPlayback
                         mode:AVAudioSessionModeDefault
                      options:AVAudioSessionCategoryOptionMixWithOthers
                        error:&error] || ![session setActive:YES error:&error]) {
        NSLog(@"Underhand could not activate game audio: %@", error);
    }
}
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    [self activateAudio];
    application.idleTimerDisabled = YES;
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController=[Player new];
    [self.window makeKeyAndVisible];
    return YES;
}
- (void)applicationWillResignActive:(UIApplication *)application {
    tl_sdl_set_paused(true);
    tl_audio_set_paused(true);
}
- (void)applicationDidBecomeActive:(UIApplication *)application {
    [self activateAudio];
    tl_audio_set_paused(false);
    tl_sdl_set_paused(false);
}
@end
int main(int argc,char **argv) { @autoreleasepool { return UIApplicationMain(argc,argv,nil,NSStringFromClass(App.class)); } }
// This host only loads ahead-of-time signed libraries.
void *tl_find_stikdebug_prewarmed(void) { return NULL; }
