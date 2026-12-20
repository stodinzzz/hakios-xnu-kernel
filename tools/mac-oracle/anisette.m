// anisette.m — génère les headers Anisette réels d'un Mac via AuthKit (AKAnisetteProvisioningController)
// macOS 27 : AMSAnisette renvoie une promesse vide hors runloop ; on passe par le contrôleur AK + runloop.
//
// Interface (consommée par anisette_server.py) :
//   ./anisette                        -> JSON headers de base (type 1) sur stdout
//   ./anisette --headers <type> <dsid>-> JSON headers pour type/dsid
//   ./anisette --sp-daemon            -> lignes JSON stdin -> lignes JSON stdout
//                                         {"cmd":"headers","type":2,"dsid":N} -> {"ok":true,"headers":{...}}
//                                         {"cmd":"sp_start"|"sp_finish",...}   -> provisioning machine (StartProvisioning)
#import <Foundation/Foundation.h>
#import <Accounts/Accounts.h>
#import <objc/runtime.h>
#import <dlfcn.h>

static void loadAll(void) {
    dlopen("/System/Library/PrivateFrameworks/AuthKit.framework/AuthKit", RTLD_NOW | RTLD_GLOBAL);
    dlopen("/System/Library/PrivateFrameworks/AppleMediaServices.framework/AppleMediaServices", RTLD_NOW | RTLD_GLOBAL);
    dlopen("/System/Library/PrivateFrameworks/StoreServices.framework/StoreServices", RTLD_NOW | RTLD_GLOBAL);
}

// Appelle -anisetteDataForURLRequest:completion: sur un AKAnisetteProvisioningController, synchrone (runloop).
static id akAnisetteData(NSURLRequest *req) {
    Class DC = NSClassFromString(@"AKDevice");
    Class CC = NSClassFromString(@"AKAnisetteProvisioningController");
    if (!DC || !CC) return nil;
    id device = [[DC alloc] init];
    SEL initSel = NSSelectorFromString(@"initForDevice:provider:");
    id ctrl = nil;
    NSInvocation *inv = [NSInvocation invocationWithMethodSignature:[[CC alloc] methodSignatureForSelector:initSel]];
    [inv setTarget:[CC alloc]]; [inv setSelector:initSel];
    id provider = nil;
    [inv setArgument:&device atIndex:2];
    [inv setArgument:&provider atIndex:3];
    [inv invoke];
    [inv getReturnValue:&ctrl];
    if (!ctrl) return nil;
    __block id result = nil;
    __block int done = 0;
    SEL sel = NSSelectorFromString(@"anisetteDataForURLRequest:completion:");
    NSInvocation *call = [NSInvocation invocationWithMethodSignature:[ctrl methodSignatureForSelector:sel]];
    [call setTarget:ctrl]; [call setSelector:sel];
    [call setArgument:&req atIndex:2];
    void (^completion)(id, id) = ^(id data, id err) { result = data; done = 1; };
    void *blk = Block_copy(completion);
    [call setArgument:&blk atIndex:3];
    [call invoke];
    NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:60];
    while (!done && [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:limit]) {}
    Block_release(blk);
    return result;
}

static NSString *b64(id data) {
    if ([data isKindOfClass:[NSData class]]) return [data base64EncodedStringWithOptions:0];
    if ([data isKindOfClass:[NSString class]]) return [[data dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];
    return nil;
}

// Construit le dictionnaire de headers à partir de AKAnisetteData (+ device pour le serial)
static NSDictionary *headersFromData(id data, id device) {
    if (!data) return nil;
    NSMutableDictionary *h = [NSMutableDictionary dictionary];
    NSString *otp = b64([data valueForKey:@"oneTimePassword"]);
    NSString *mid = b64([data valueForKey:@"machineID"]);
    NSString *ri  = b64([data valueForKey:@"routingInfo"]);
    if (otp) { h[@"X-Apple-I-MD"] = otp; h[@"X-Apple-MD"] = otp; }
    if (mid) { h[@"X-Apple-I-MD-M"] = mid; h[@"X-Apple-MD-M"] = mid; }
    if (ri)  h[@"X-Apple-I-MD-RINFO"] = ri;
    NSString *serial = nil;
    @try { serial = [device valueForKey:@"serialNumber"]; } @catch (id e) {}
    if (!serial) @try { serial = [device valueForKey:@"MLBSerialNumber"]; } @catch (id e) {}
    if (serial) h[@"X-Apple-I-SRL-NO"] = [[serial dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0];
    return h;
}

static void printJSON(id obj) {
    NSData *j = [NSJSONSerialization dataWithJSONObject:obj options:0 error:nil];
    printf("%s\n", [[NSString alloc] initWithData:j encoding:NSUTF8StringEncoding].UTF8String);
    fflush(stdout);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        loadAll();
        NSString *mode = argc > 1 ? [NSString stringWithUTF8String:argv[1]] : @"headers";

        if ([mode isEqualToString:@"--sp-daemon"]) {
            // lit des lignes JSON sur stdin, répond une ligne JSON par requête
            NSMutableData *buf = [NSMutableData data];
            char chunk[8192];
            NSInputStream *in = [NSInputStream inputStreamWithFileAtPath:@"/dev/stdin"];
            [in open];
            while (YES) {
                NSInteger r = [in read:(uint8_t *)chunk maxLength:sizeof(chunk)];
                if (r <= 0) break;
                [buf appendBytes:chunk length:r];
                NSData *nl = [@"\n" dataUsingEncoding:NSUTF8StringEncoding];
                NSRange rng;
                while ((rng = [buf rangeOfData:nl options:0 range:NSMakeRange(0, buf.length)]).location != NSNotFound) {
                    NSData *ld = [buf subdataWithRange:NSMakeRange(0, rng.location)];
                    [buf replaceBytesInRange:NSMakeRange(0, rng.location + 1) withBytes:NULL length:0];
                    NSString *line = [[NSString alloc] initWithData:ld encoding:NSUTF8StringEncoding];
                    if (!line.length) continue;
                    NSDictionary *req = [NSJSONSerialization JSONObjectWithData:[line dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
                    NSString *cmd = req[@"cmd"];
                    NSMutableDictionary *res = [NSMutableDictionary dictionaryWithDictionary:@{@"ok": @YES}];
                    if ([cmd isEqualToString:@"headers"]) {
                        NSURLRequest *rq = [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://buy.itunes.apple.com/WebObjects/MZBuy.woa/wa/"]];
                        id data = akAnisetteData(rq);
                        NSDictionary *h = headersFromData(data, [[NSClassFromString(@"AKDevice") alloc] init]);
                        if (h) res[@"headers"] = h; else { res[@"ok"] = @NO; res[@"err"] = @"no anisette data"; }
                    } else if ([cmd isEqualToString:@"sp_start"] || [cmd isEqualToString:@"sp_finish"]) {
                        // StartProvisioning / finishMachineProvisioning via -provisionWithCompletion:
                        Class CC = NSClassFromString(@"AKAnisetteProvisioningController");
                        id device = [[NSClassFromString(@"AKDevice") alloc] init];
                        id ctrl = nil;
                        SEL initSel = NSSelectorFromString(@"initForDevice:provider:");
                        NSInvocation *inv = [NSInvocation invocationWithMethodSignature:[[CC alloc] methodSignatureForSelector:initSel]];
                        [inv setTarget:[CC alloc]]; [inv setSelector:initSel];
                        id provider = nil;
                        [inv setArgument:&device atIndex:2]; [inv setArgument:&provider atIndex:3];
                        [inv invoke]; [inv getReturnValue:&ctrl];
                        __block int done = 0; __block id err = nil;
                        SEL psel = NSSelectorFromString(@"provisionWithCompletion:");
                        if ([ctrl respondsToSelector:psel]) {
                            NSInvocation *pc = [NSInvocation invocationWithMethodSignature:[ctrl methodSignatureForSelector:psel]];
                            [pc setTarget:ctrl]; [pc setSelector:psel];
                            void (^c2)(id) = ^(id e) { err = e; done = 1; };
                            void *b2 = Block_copy(c2);
                            [pc setArgument:&b2 atIndex:2];
                            [pc invoke];
                            NSDate *limit = [NSDate dateWithTimeIntervalSinceNow:120];
                            while (!done && [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:limit]) {}
                            Block_release(b2);
                            if (err) { res[@"ok"] = @NO; res[@"err"] = [err description]; }
                            else res[@"provisioned"] = @YES;
                        } else { res[@"ok"] = @NO; res[@"err"] = @"no provisionWithCompletion:"; }
                    } else {
                        res[@"ok"] = @NO; res[@"err"] = @"unknown cmd";
                    }
                    printJSON(res);
                }
            }
            [in close];
            return 0;
        }

        // mode headers (défaut ou --headers type dsid)
        NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://buy.itunes.apple.com/WebObjects/MZBuy.woa/wa/"]];
        id data = akAnisetteData(req);
        NSDictionary *h = headersFromData(data, [[NSClassFromString(@"AKDevice") alloc] init]);
        if (!h) { fprintf(stderr, "akAnisetteData a échoué\n"); return 1; }
        printJSON(h);
        return 0;
    }
}
