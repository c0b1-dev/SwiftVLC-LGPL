// check-paused-seek.m — the program scripts/check-paused-seek.sh builds and runs (patch 0009).
//
// Plays a film the way Cobi Player does: VideoToolbox decoding into an app-owned
// AVSampleBufferDisplayLayer that the samplebufferdisplay vout adopts (patch 0004). Then it
// pauses, jumps back 10 s while paused, plays again and counts the pictures the engine decodes
// in the 3 s after that. Without patch 0009 the decoder thread is stuck waiting for a picture
// slot the paused output never freed, and the count stays at 0 for good.
//
// It counts decoded pictures, not different ones: a paused output keeps showing its last picture,
// so what reaches the layer says nothing; the decoder's own count does.
//
//   check-paused-seek <film>      exit 0: the picture runs; 1: it stands; 2: no picture before the pause

#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#include <vlc/vlc.h>
#include <pthread.h>
#include <stdio.h>
#include <unistd.h>

// The app's drawable, as SwiftVLC's AdoptedLayerDrawableView: hosts the layer and hands it to the
// vout when it opens (patch 0004's VLCSampleBufferLayerProviding).
@interface AdoptedLayerView : UIView
@end
@implementation AdoptedLayerView {
    AVSampleBufferDisplayLayer *_provided;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _provided = [AVSampleBufferDisplayLayer new];
        _provided.frame = self.bounds;
        [self.layer addSublayer:_provided];
    }
    return self;
}
- (AVSampleBufferDisplayLayer *)vlc_providedSampleBufferLayer { return _provided; }
@end

static AdoptedLayerView *view;
static libvlc_media_t *media;

static long long decoded(void) {
    libvlc_media_stats_t stats;
    return libvlc_media_get_stats(media, &stats) ? (long long)stats.i_decoded_video : -1;
}

static void *run(void *film) {
    const char *args[] = { "--no-video-title-show", "--aout=adummy" };   // never a sound
    libvlc_instance_t *vlc = libvlc_new(2, args);
    media = libvlc_media_new_path(film);
    libvlc_media_player_t *player = libvlc_media_player_new(vlc);
    libvlc_media_player_set_media(player, media);
    libvlc_media_player_set_nsobject(player, (__bridge void *)view);
    libvlc_media_player_play(player);
    sleep(3);
    libvlc_media_player_set_time(player, 60000, true);
    sleep(4);
    if (decoded() < 10) {
        printf("no picture before the pause (%lld decoded): the engine did not play the film\n", decoded());
        fflush(stdout);
        _exit(2);
    }
    libvlc_media_player_set_pause(player, 1);
    sleep(1);
    libvlc_media_player_set_time(player, libvlc_media_player_get_time(player) - 10000, true);
    sleep(3);
    libvlc_media_player_set_pause(player, 0);
    sleep(1);
    long long before = decoded();
    sleep(3);
    long long count = decoded() - before;
    printf("%lld pictures decoded in the 3 s after play: %s\n", count,
           count >= 10 ? "the picture runs" : "FROZEN");
    fflush(stdout);   // _exit drops what stdio still holds
    _exit(count >= 10 ? 0 : 1);
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "usage: %s <film>\n", argv[0]);
        return 2;
    }
    @autoreleasepool {
        view = [[AdoptedLayerView alloc] initWithFrame:CGRectMake(0, 0, 320, 180)];
        pthread_t thread;
        pthread_create(&thread, NULL, run, argv[1]);
        CFRunLoopRun();   // the vout's display work runs on the main thread
    }
    return 0;
}
