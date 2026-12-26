#import <UIKit/UIKit.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <QCSDK/QCSDKManager.h>
#import <QCSDK/QCSDKCmdCreator.h>

@interface VC : UIViewController <CBCentralManagerDelegate>
@property CBCentralManager *bt;
@property CBPeripheral *glasses;
@property UILabel *status;
@end

@implementation VC
- (UIButton *)button:(NSString *)title action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont boldSystemFontOfSize:22];
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.status = [UILabel new];
    self.status.numberOfLines = 0;
    self.status.textAlignment = NSTextAlignmentCenter;
    self.status.text = @"Allume les lunettes puis touche Connecter";
    UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[self.status,
        [self button:@"Connecter" action:@selector(scan)],
        [self button:@"Batterie" action:@selector(battery)],
        [self button:@"Photo" action:@selector(photo)]]];
    s.axis = UILayoutConstraintAxisVertical;
    s.spacing = 32;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:s];
    [NSLayoutConstraint activateConstraints:@[
        [s.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [s.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24],
        [s.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24]]];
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
        [self say:ok ? @"Connecté" : @"Échec de l'initialisation"];
    }];
}
- (void)centralManager:(CBCentralManager *)c didFailToConnectPeripheral:(CBPeripheral *)p error:(NSError *)e {
    [self say:@"Connexion impossible"];
}
- (void)battery {
    [QCSDKCmdCreator getDeviceBattery:^(NSInteger level, BOOL charging) {
        [self say:[NSString stringWithFormat:@"Batterie : %ld %%", (long)level]];
    } fail:^{ [self say:@"Batterie illisible"]; }];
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
    self.window.rootViewController = [VC new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }
}
