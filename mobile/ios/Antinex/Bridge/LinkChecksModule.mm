#import <UserNotifications/UserNotifications.h>
#import <React/RCTDefaultReactNativeFactoryDelegate.h>
#import <AntinexSpec/AntinexSpec.h>
#import <AuthenticationServices/AuthenticationServices.h>
#import "Antinex-Swift.h"

@interface LinkChecksModule : NSObject <NativeLinkChecksSpec>
@end

@implementation LinkChecksModule {
  CheckStore *_store;
  LocalAssistant *_assistant;
  CaseReview *_review;
  Accounts *_accounts;
}

+ (NSString *)moduleName { return @"NativeLinkChecks"; }

- (instancetype)init {
  if ((self = [super init])) {
    _store = [CheckStore new];
    _assistant = [LocalAssistant new];
    _review = [CaseReview new];
    _accounts = [Accounts new];
  }
  return self;
}

- (void)account:(NSString *)action resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->_accounts perform:action finish:^(NSDictionary *result, NSString *error) {
      if (result) resolve(result);
      else reject(error ?: @"E_ACCOUNT", @"Account unavailable", nil);
    }];
  });
}

- (void)reviewStatus:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{ resolve([self->_review status]); });
}

- (void)requestReview:(NSString *)reason resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->_review request:reason finish:^(NSString *result, NSString *error) {
      if (result) resolve(result);
      else reject(error ?: @"E_REVIEW", @"Review unavailable", nil);
    }];
  });
}

- (void)cancelReview:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{ [self->_review cancel]; resolve(nil); });
}

- (void)assistantStatus:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{ resolve([self->_assistant status]); });
}

- (void)installAssistant:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->_assistant install:^(BOOL ok) {
      if (ok) resolve(nil);
      else reject(@"E_PACKAGE", @"Download unavailable", nil);
    }];
  });
}

- (void)cancelInstall:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{ [self->_assistant cancelInstall]; resolve(nil); });
}

- (void)removeAssistant:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    if ([self->_assistant remove]) resolve(nil);
    else reject(@"E_BUSY", @"Removal unavailable", nil);
  });
}

- (void)assist:(NSString *)reason locale:(NSString *)locale resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->_assistant assist:reason locale:locale finish:^(NSString *text, NSString *error) {
      if (text) resolve(text);
      else reject(error ?: @"E_ASSIST", @"Assistance unavailable", nil);
    }];
  });
}

- (void)stopAssistant:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{ [self->_assistant stop]; resolve(nil); });
}

- (void)history:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  NSError *error = nil;
  NSArray *rows = [_store historyAndReturnError:&error];
  if (rows) resolve(rows);
  else reject(@"E_LOCAL", @"History unavailable", nil);
}

- (void)verify:(NSString *)link resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  NSError *error = nil;
  NSDictionary *row = [_store verify:link error:&error];
  if (row) resolve(row);
  else if ([error.domain isEqualToString:@"com.antinex.invalid-link"]) {
    reject(@"E_LINK", @"Invalid link", nil);
  } else {
    reject(@"E_LOCAL", @"Local operation failed", nil);
  }
}

- (void)verifyText:(NSString *)message resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
    NSError *error = nil;
    NSDictionary *row = [self->_store verifyText:message error:&error];
    if (row) resolve(row);
    else if ([error.domain isEqualToString:@"com.antinex.invalid-text"]) {
      reject(@"E_TEXT", @"Invalid message", nil);
    } else {
      reject(@"E_LOCAL", @"Local operation failed", nil);
    }
  });
}

- (void)pickAudio:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->_store pickAudio:^(NSDictionary *row, NSString *error) {
      if (row) resolve(row);
      else reject(error ?: @"E_FILE", @"Audio import failed", nil);
    }];
  });
}

- (void)language:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  resolve([[NSUserDefaults standardUserDefaults] stringForKey:@"language"] ?: @"");
}

- (void)setLanguage:(NSString *)locale resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  if (![locale isEqualToString:@"en-US"] && ![locale isEqualToString:@"es-419"]) {
    reject(@"E_LOCALE", @"Invalid language", nil);
    return;
  }
  [[[NSUserDefaults alloc] initWithSuiteName:@"group.com.antinex"] setObject:locale forKey:@"language"];
  [[NSUserDefaults standardUserDefaults] setObject:locale forKey:@"language"];
  resolve(nil);
}

- (void)syncInbox:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  [_store syncInbox:^(NSString *identifier) {
    if (identifier) resolve(identifier);
    else reject(@"E_IMPORT", @"Import failed", nil);
  }];
}

- (void)listenerConnected:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  resolve(@NO);
}

- (void)requestAlerts:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  [[UNUserNotificationCenter currentNotificationCenter]
    requestAuthorizationWithOptions:UNAuthorizationOptionAlert
    completionHandler:^(BOOL granted, NSError *error) {
      if (error) reject(@"E_PERMISSION", @"Alert permission unavailable", nil);
      else resolve(@(granted));
    }];
}

- (void)notificationAccess:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  resolve(@NO);
}

- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:
    (const facebook::react::ObjCTurboModule::InitParams &)params {
  return std::make_shared<facebook::react::NativeLinkChecksSpecJSI>(params);
}
@end
