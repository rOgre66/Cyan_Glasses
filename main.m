#import <UIKit/UIKit.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <QCSDK/QCSDKManager.h>
#import <QCSDK/QCSDKCmdCreator.h>

@interface VC : UIViewController <CBCentralManagerDelegate>
@property CBCentralManager *bt;
@property CBPeripheral *glasses;
@property UILabel *status;
@property BOOL filming;
@property BOOL recording;
@end

@implementation VC
#define RGB(x) [UIColor colorWithRed:(((x)>>16)&255)/255.0 green:(((x)>>8)&255)/255.0 blue:((x)&255)/255.0 alpha:1]
- (UIButton *)button:(NSString *)title icon:(NSString *)icon main:(BOOL)isMain action:(SEL)action {
    UIButtonConfiguration *c = [UIButtonConfiguration filledButtonConfiguration];
    c.title = title;
    c.image = [UIImage systemImageNamed:icon];
    c.imagePadding = 10;
    c.baseBackgroundColor = isMain ? RGB(0xC6F45D) : RGB(0x242833);
    c.baseForegroundColor = isMain ? RGB(0x0D0F13) : RGB(0xF5F6F8);
    c.background.cornerRadius = 18;
    c.cornerStyle = UIButtonConfigurationCornerStyleFixed;
    UIButton *b = [UIButton buttonWithConfiguration:c primaryAction:nil];
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [b.heightAnchor constraintEqualToConstant:isMain ? 72 : 60].active = YES;
    return b;
}
- (UILabel *)label:(NSString *)t size:(CGFloat)size color:(UIColor *)color {
    UILabel *l = [UILabel new];
    l.text = t;
    l.textColor = color;
    l.font = [UIFont boldSystemFontOfSize:size];
    l.numberOfLines = 0;
    return l;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = RGB(0x0D0F13);
    self.status = [self label:@"Allume les lunettes puis touche Connecter" size:18 color:RGB(0xC6F45D)];
    UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self label:@"Mes lunettes" size:15 color:RGB(0xA4ABB8)],
        [self label:@"Bonjour" size:34 color:RGB(0xF5F6F8)],
        self.status,
        [self button:@"Connecter" icon:@"antenna.radiowaves.left.and.right" main:YES action:@selector(scan)],
        [self button:@"Prendre une photo" icon:@"camera.fill" main:NO action:@selector(photo)],
        [self button:@"Filmer / Arrêter" icon:@"video.fill" main:NO action:@selector(video)],
        [self button:@"Audio / Arrêter" icon:@"mic.fill" main:NO action:@selector(audio)]]];
    s.axis = UILayoutConstraintAxisVertical;
    s.spacing = 16;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:s];
    [NSLayoutConstraint activateConstraints:@[
        [s.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:24],
        [s.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20],
        [s.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20]]];
    self.bt = [[CBCentralManager alloc] initWithDelegate:self queue:nil];
}
- (void)say:(NSString *)t { dispatch_async(dispatch_get_main_queue(), ^{ self.status.text = t; }); }
- (void)centralManagerDidUpdateState:(CBCentralManager *)c {
    if (c.state != CBManagerStatePoweredOn) [self say:@"Active le Bluetooth et autorise l'application"];
}
- (void)scan {
    if (self.bt.state != CBManagerStatePoweredOn) return;
    [self say:@"Recherche de CS2503…"];
    [self.bt scanForPeripheralsWithServices:nil options:nil];
}
- (void)centralManager:(CBCentralManager *)c didDiscoverPeripheral:(CBPeripheral *)p advertisementData:(NSDictionary *)d RSSI:(NSNumber *)r {
    NSString *name = d[CBAdvertisementDataLocalNameKey] ?: p.name;
    if (name) [self say:[NSString stringWithFormat:@"Recherche… vu : %@", name]];
    if (![name.uppercaseString containsString:@"CS2503"]) return;
    [c stopScan];
    self.glasses = p;
    [c connectPeripheral:p options:nil];
}
- (void)centralManager:(CBCentralManager *)c didConnectPeripheral:(CBPeripheral *)p {
    [[QCSDKManager shareInstance] addPeripheral:p finished:^(BOOL ok) {
        if (ok) { dispatch_async(dispatch_get_main_queue(), ^{ [self battery]; }); }
        else [self say:@"Échec de l'initialisation"];
    }];
}
- (void)centralManager:(CBCentralManager *)c didFailToConnectPeripheral:(CBPeripheral *)p error:(NSError *)e {
    [self say:@"Connexion impossible"];
}
- (void)battery {
    [QCSDKCmdCreator getDeviceBattery:^(NSInteger level, BOOL charging) {
        [self say:[NSString stringWithFormat:@"Connecté · Batterie : %ld %%", (long)level]];
    } fail:^{ [self say:@"Batterie illisible"]; }];
}
- (void)video {
    BOOL start = !self.filming;
    [QCSDKCmdCreator setDeviceMode:start ? QCOperatorDeviceModeVideo : QCOperatorDeviceModeVideoStop success:^{
        self.filming = start;
        [self say:start ? @"Enregistrement en cours…" : @"Vidéo arrêtée"];
    } fail:^(NSInteger code) { [self say:[NSString stringWithFormat:@"Erreur vidéo %ld", (long)code]]; }];
}
- (void)audio {
    BOOL start = !self.recording;
    [QCSDKCmdCreator setDeviceMode:start ? QCOperatorDeviceModeAudio : QCOperatorDeviceModeAudioStop success:^{
        self.recording = start;
        [self say:start ? @"Audio en cours…" : @"Audio arrêté"];
    } fail:^(NSInteger code) { [self say:[NSString stringWithFormat:@"Erreur audio %ld", (long)code]]; }];
}
- (void)photo {
    [QCSDKCmdCreator setDeviceMode:QCOperatorDeviceModePhoto success:^{
        [self say:@"Photo prise"];
    } fail:^(NSInteger code) { [self say:[NSString stringWithFormat:@"Erreur photo %ld", (long)code]]; }];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    UITabBarController *tabs = [UITabBarController new];
    NSArray *names = @[@"Accueil", @"Direct", @"Galerie", @"Assistant"];
    NSArray *icons = @[@"house.fill", @"video.fill", @"photo.fill", @"sparkles"];
    NSMutableArray *pages = [NSMutableArray new];
    for (int i = 0; i < 4; i++) {
        UIViewController *page = i == 0 ? [VC new] : [UIViewController new];
        if (i > 0) {
            UILabel *soon = [[UILabel alloc] initWithFrame:UIScreen.mainScreen.bounds];
            soon.text = @"Bientôt disponible";
            soon.textColor = UIColor.lightGrayColor;
            soon.textAlignment = NSTextAlignmentCenter;
            page.view.backgroundColor = UIColor.blackColor;
            [page.view addSubview:soon];
        }
        page.tabBarItem = [[UITabBarItem alloc] initWithTitle:nil image:[UIImage systemImageNamed:icons[i]] tag:i];
        page.tabBarItem.accessibilityLabel = names[i];
        [pages addObject:page];
    }
    tabs.viewControllers = pages;
    tabs.tabBar.tintColor = [UIColor colorWithRed:0.78 green:0.96 blue:0.36 alpha:1];
    self.window.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }
}
