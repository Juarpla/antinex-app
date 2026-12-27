#import <UserNotifications/UserNotifications.h>
#import <React/RCTDefaultReactNativeFactoryDelegate.h>
#import <AntinexSpec/AntinexSpec.h>
#import <AuthenticationServices/AuthenticationServices.h>
#import "Antinex-Swift.h"

@interface VaultModule : NSObject <NativeVaultSpec>
@end

@implementation VaultModule
+ (NSString *)moduleName { return @"NativeVault"; }

- (void)unlock:(NSString *)reason resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [[VaultStore instance] unlock:reason completion:^(NSDictionary *result, NSString *error) {
      if (error) reject(error, @"Vault unavailable", nil);
      else resolve(result);
    }];
  });
}

- (void)save:(NSString *)token payload:(NSString *)payload resolve:(RCTPromiseResolveBlock)resolve
      reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [[VaultStore instance] save:token payload:payload completion:^(NSString *error) {
      if (error) reject(error, @"Save failed", nil);
      else resolve(nil);
    }];
  });
}

- (void)lock:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [[VaultStore instance] lock];
    resolve(nil);
  });
}

- (void)review:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [[VaultStore instance] review:^(NSDictionary *result) { resolve(result); }];
  });
}

- (void)pickText:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [[VaultStore instance] pickText:^(NSString *text, NSString *error) {
      if (error) reject(error, @"Import cancelled or failed", nil);
      else resolve(text);
    }];
  });
}

- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:
    (const facebook::react::ObjCTurboModule::InitParams &)params {
  return std::make_shared<facebook::react::NativeVaultSpecJSI>(params);
}
@end
