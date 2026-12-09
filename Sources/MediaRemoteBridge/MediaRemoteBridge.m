#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef void (*MRGetNowPlayingInfoFn)(dispatch_queue_t queue, void (^completion)(NSDictionary *info));
typedef void (*MRGetIsPlayingFn)(dispatch_queue_t queue, void (^completion)(Boolean isPlaying));
typedef void (*MRRegisterNotificationsFn)(dispatch_queue_t queue);
typedef Boolean (*MRSendCommandFn)(uint32_t command, NSDictionary *userInfo);

@interface MRBridge : NSObject
+ (void)start;
@end

static MRGetNowPlayingInfoFn sGetInfo = NULL;
static MRGetIsPlayingFn sGetIsPlaying = NULL;
static MRRegisterNotificationsFn sRegisterNotifications = NULL;
static MRSendCommandFn sSendCommand = NULL;
static NSString *sLastSentArtworkKey = @"";
static NSTimer *sPollTimer = nil;

static void emitCurrentState(void) {
    if (!sGetInfo) return;

    sGetInfo(dispatch_get_main_queue(), ^(NSDictionary *info) {
        NSString *title = [info[@"kMRMediaRemoteNowPlayingInfoTitle"] isKindOfClass:[NSString class]]
            ? [info[@"kMRMediaRemoteNowPlayingInfoTitle"] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
            : @"";
        NSString *artist = [info[@"kMRMediaRemoteNowPlayingInfoArtist"] isKindOfClass:[NSString class]]
            ? [info[@"kMRMediaRemoteNowPlayingInfoArtist"] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
            : @"";
        NSString *album = [info[@"kMRMediaRemoteNowPlayingInfoAlbum"] isKindOfClass:[NSString class]]
            ? [info[@"kMRMediaRemoteNowPlayingInfoAlbum"] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
            : @"";

        double duration = [info[@"kMRMediaRemoteNowPlayingInfoDuration"] isKindOfClass:[NSNumber class]]
            ? [info[@"kMRMediaRemoteNowPlayingInfoDuration"] doubleValue] : 0.0;
        double elapsed = [info[@"kMRMediaRemoteNowPlayingInfoElapsedTime"] isKindOfClass:[NSNumber class]]
            ? [info[@"kMRMediaRemoteNowPlayingInfoElapsedTime"] doubleValue] : 0.0;
        double rate = [info[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] isKindOfClass:[NSNumber class]]
            ? [info[@"kMRMediaRemoteNowPlayingInfoPlaybackRate"] doubleValue] : 0.0;

        NSDate *ts = [info[@"kMRMediaRemoteNowPlayingInfoTimestamp"] isKindOfClass:[NSDate class]]
            ? info[@"kMRMediaRemoteNowPlayingInfoTimestamp"] : [NSDate date];
        double tsEpoch = [ts timeIntervalSince1970];

        id rawArtId = info[@"kMRMediaRemoteNowPlayingInfoArtworkIdentifier"];
        NSString *artId = [rawArtId isKindOfClass:[NSString class]]
            ? rawArtId
            : ([rawArtId isKindOfClass:[NSNumber class]] ? [rawArtId stringValue] : [NSString stringWithFormat:@"%@|%@|%@", title, artist, album]);

        NSData *artData = [info[@"kMRMediaRemoteNowPlayingInfoArtworkData"] isKindOfClass:[NSData class]]
            ? info[@"kMRMediaRemoteNowPlayingInfoArtworkData"] : nil;

        NSString *artKey = artData.length > 0
            ? [NSString stringWithFormat:@"%@-%lu", artId, (unsigned long)artData.length]
            : @"";

        NSString *artBase64 = nil;
        if (artKey.length > 0 && ![artKey isEqualToString:sLastSentArtworkKey]) {
            sLastSentArtworkKey = artKey;
            artBase64 = [artData base64EncodedStringWithOptions:0];
        } else if (title.length == 0) {
            sLastSentArtworkKey = @"";
        }

        void (^finish)(Boolean) = ^(Boolean appIsPlaying) {
            BOOL playing = (appIsPlaying != 0) || (rate > 0.0);
            NSMutableDictionary *payload = [NSMutableDictionary dictionary];
            payload[@"title"] = title;
            payload[@"artist"] = artist;
            payload[@"album"] = album;
            payload[@"duration"] = @(duration);
            payload[@"elapsed"] = @(elapsed);
            payload[@"timestamp"] = @(tsEpoch);
            payload[@"rate"] = @(rate);
            payload[@"isPlaying"] = @(playing);
            payload[@"artworkKey"] = artKey;
            if (artBase64 != nil) {
                payload[@"artworkBase64"] = artBase64;
            }

            NSError *err = nil;
            NSData *jsonData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&err];
            if (jsonData && !err) {
                fwrite(jsonData.bytes, 1, jsonData.length, stdout);
                fputc('\n', stdout);
                fflush(stdout);
            }
        };

        if (sGetIsPlaying) {
            sGetIsPlaying(dispatch_get_main_queue(), ^(Boolean isPlaying) {
                finish(isPlaying);
            });
        } else {
            finish(rate > 0.0);
        }
    });
}

@implementation MRBridge

+ (void)start {
    void *handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    if (!handle) return;

    sGetInfo = (MRGetNowPlayingInfoFn)dlsym(handle, "MRMediaRemoteGetNowPlayingInfo");
    sGetIsPlaying = (MRGetIsPlayingFn)dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationIsPlaying");
    sRegisterNotifications = (MRRegisterNotificationsFn)dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications");
    sSendCommand = (MRSendCommandFn)dlsym(handle, "MRMediaRemoteSendCommand");

    if (sRegisterNotifications) {
        sRegisterNotifications(dispatch_get_main_queue());
    }

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    NSArray<NSString *> *names = @[
        @"kMRMediaRemoteNowPlayingInfoDidChangeNotification",
        @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
        @"kMRMediaRemoteNowPlayingApplicationDidChangeNotification"
    ];
    for (NSString *name in names) {
        [nc addObserverForName:name object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification * _Nonnull note) {
            emitCurrentState();
        }];
    }

    // Read commands from stdin; exit cleanly on EOF when parent exits.
    NSFileHandle *stdinHandle = [NSFileHandle fileHandleWithStandardInput];
    stdinHandle.readabilityHandler = ^(NSFileHandle *handle) {
        NSData *data = handle.availableData;
        if (data.length == 0) {
            exit(0);
        }
        NSString *cmdStr = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        for (NSString *line in [cmdStr componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
            NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (trimmed.length == 0) continue;
            dispatch_async(dispatch_get_main_queue(), ^{
                if ([trimmed isEqualToString:@"refresh"]) {
                    emitCurrentState();
                    return;
                }
                if ([trimmed isEqualToString:@"toggle"] && sSendCommand) {
                    sSendCommand(2, nil);
                } else if ([trimmed isEqualToString:@"play"] && sSendCommand) {
                    sSendCommand(0, nil);
                } else if ([trimmed isEqualToString:@"pause"] && sSendCommand) {
                    sSendCommand(1, nil);
                } else if ([trimmed isEqualToString:@"next"] && sSendCommand) {
                    sSendCommand(4, nil);
                } else if ([trimmed isEqualToString:@"prev"] && sSendCommand) {
                    sSendCommand(5, nil);
                }
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    emitCurrentState();
                });
            });
        }
    };

    // Emit immediately and also keep a gentle 4s backup sync
    emitCurrentState();
    sPollTimer = [NSTimer scheduledTimerWithTimeInterval:4.0 repeats:YES block:^(NSTimer * _Nonnull timer) {
        emitCurrentState();
    }];
}

@end
