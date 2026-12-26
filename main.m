#import <UIKit/UIKit.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <QuickLook/QuickLook.h>
#import <QuickLookThumbnailing/QuickLookThumbnailing.h>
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

@interface Gallery : UITableViewController <QLPreviewControllerDataSource>
@property NSArray *files;
@property NSString *ip;
@property NSURL *local;
@property NSMutableDictionary *thumbs;
@end
@implementation Gallery
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Galerie";
    self.files = @[];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"1. Wi-Fi" style:UIBarButtonItemStylePlain target:self action:@selector(openWifi)];
    self.navigationItem.rightBarButtonItems = @[
        [[UIBarButtonItem alloc] initWithTitle:@"2. Charger" style:UIBarButtonItemStylePlain target:self action:@selector(load)],
        [[UIBarButtonItem alloc] initWithTitle:@"Fin" style:UIBarButtonItemStylePlain target:self action:@selector(stop)]];
}
- (void)alert:(NSString *)t {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.title = @"Galerie";
        UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:t preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    });
}
- (void)wait:(NSString *)ssid pass:(NSString *)pass try:(int)n {
    void (^again)(void) = ^{
        if (n >= 10) { [self alert:[NSString stringWithFormat:@"Les lunettes ne confirment pas leur Wi-Fi (%@). Redémarre-les et réessaie.", ssid]]; return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self wait:ssid pass:pass try:n + 1]; });
    };
    [QCSDKCmdCreator getDeviceWifiIPSuccess:^(NSString *ip) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!ip.length) { again(); return; }
            UIPasteboard.generalPasteboard.string = pass;
            [self alert:[NSString stringWithFormat:@"Wi-Fi prêt. Dans Réglages > Wi-Fi, rejoins :\n%@\nMot de passe (copié) : %@\n\nReviens ici et touche 2. Charger", ssid, pass]];
        });
    } failed:^{ dispatch_async(dispatch_get_main_queue(), again); }];
}
- (void)openWifi {
    self.title = @"Ouverture…";
    [QCSDKCmdCreator openWifiWithMode:QCOperatorDeviceModeTransfer success:^(NSString *ssid, NSString *pass) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self wait:ssid pass:pass try:1]; });
    } fail:^(NSInteger code) { [self alert:[NSString stringWithFormat:@"Impossible d'ouvrir le Wi-Fi (%ld). Reconnecte les lunettes.", (long)code]]; }];
}
- (NSURLRequest *)request:(NSString *)name ip:(NSString *)ip {
    NSString *path = [name stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet];
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"http://%@/files/%@", ip, path]];
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:8];
    q.allowsCellularAccess = NO;
    return q;
}
- (void)get:(NSString *)name done:(void (^)(NSData *))done {
    [[NSURLSession.sharedSession dataTaskWithRequest:[self request:name ip:self.ip] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        if (e || ((NSHTTPURLResponse *)r).statusCode != 200) { [self alert:[NSString stringWithFormat:@"Échec : %@", e.localizedDescription ?: @"fichier refusé"]]; return; }
        dispatch_async(dispatch_get_main_queue(), ^{ done(d); });
    }] resume];
}
- (void)probe:(NSArray *)ips index:(NSUInteger)i log:(NSString *)log {
    if (i >= ips.count) { [self alert:[@"Lunettes injoignables.\n" stringByAppendingString:log]]; return; }
    [[NSURLSession.sharedSession dataTaskWithRequest:[self request:@"media.config" ip:ips[i]] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (e || ((NSHTTPURLResponse *)r).statusCode != 200) {
                NSString *why = e.localizedDescription ?: [NSString stringWithFormat:@"code %ld", (long)((NSHTTPURLResponse *)r).statusCode];
                [self probe:ips index:i + 1 log:i == 0 ? [NSString stringWithFormat:@"%@ : %@", ips[0], why] : log];
                return;
            }
            self.ip = ips[i];
            NSString *text = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
            NSMutableArray *list = [NSMutableArray new];
            for (NSString *line in [text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
                NSString *n = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
                if (n.length) [list addObject:n];
            }
            self.files = list;
            self.thumbs = [NSMutableDictionary new];
            self.tableView.rowHeight = 92;
            [self.tableView reloadData];
            [self thumb:0 list:list];
            if (!list.count) [self alert:@"Aucun fichier"];
        });
    }] resume];
}
- (void)thumb:(NSUInteger)i list:(NSArray *)list {
    if (list != self.files || i >= list.count) return;
    NSString *name = list[i];
    if ([name.pathExtension.lowercaseString isEqualToString:@"opus"]) { [self thumb:i + 1 list:list]; return; }
    [[NSURLSession.sharedSession dataTaskWithRequest:[self request:name ip:self.ip] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        if (e || ((NSHTTPURLResponse *)r).statusCode != 200) { dispatch_async(dispatch_get_main_queue(), ^{ [self thumb:i + 1 list:list]; }); return; }
        NSURL *file = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name.lastPathComponent]];
        [d writeToURL:file atomically:YES];
        QLThumbnailGenerationRequest *q = [[QLThumbnailGenerationRequest alloc] initWithFileAtURL:file size:CGSizeMake(72, 72) scale:3 representationTypes:QLThumbnailGenerationRequestRepresentationTypeThumbnail];
        [QLThumbnailGenerator.sharedGenerator generateBestRepresentationForRequest:q completionHandler:^(QLThumbnailRepresentation *t, NSError *err) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (list != self.files) return;
                if (t) self.thumbs[name] = t.UIImage;
                [self.tableView reloadData];
                [self thumb:i + 1 list:list];
            });
        }];
    }] resume];
}
- (void)search:(NSString *)first {
    NSMutableArray *ips = [NSMutableArray new];
    if (first.length) [ips addObject:first];
    [ips addObjectsFromArray:@[@"192.168.31.1", @"192.168.43.1", @"192.168.4.1", @"192.168.123.1", @"192.168.137.1", @"192.168.100.1", @"192.168.1.1", @"192.168.0.1"]];
    dispatch_async(dispatch_get_main_queue(), ^{ [self probe:ips index:0 log:@""]; });
}
- (void)load {
    [QCSDKCmdCreator getDeviceWifiIPSuccess:^(NSString *ip) { [self search:ip]; } failed:^{ [self search:nil]; }];
}
- (void)stop { [QCSDKCmdCreator setDeviceMode:QCOperatorDeviceModeTransferStop success:^{} fail:^(NSInteger c) {}]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return self.files.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    NSString *name = self.files[i.row];
    c.textLabel.text = name;
    BOOL audio = [name.pathExtension.lowercaseString isEqualToString:@"opus"];
    c.imageView.image = self.thumbs[name] ?: [UIImage systemImageNamed:audio ? @"waveform" : @"photo"];
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)i {
    [t deselectRowAtIndexPath:i animated:YES];
    NSString *name = self.files[i.row];
    [self get:name done:^(NSData *d) {
        self.local = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name.lastPathComponent]];
        [d writeToURL:self.local atomically:YES];
        QLPreviewController *q = [QLPreviewController new];
        q.dataSource = self;
        [self presentViewController:q animated:YES completion:nil];
    }];
}
- (NSInteger)numberOfPreviewItemsInPreviewController:(QLPreviewController *)c { return 1; }
- (id<QLPreviewItem>)previewController:(QLPreviewController *)c previewItemAtIndex:(NSInteger)i { return self.local; }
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
        UIViewController *page = i == 0 ? [VC new] : i == 2 ? [[UINavigationController alloc] initWithRootViewController:[Gallery new]] : [UIViewController new];
        if (i == 1 || i == 3) {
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
