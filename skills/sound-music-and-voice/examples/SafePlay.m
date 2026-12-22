#import "SafePlay.h"

BOOL SafePlay(AVAudioPlayerNode *player) {
    @try {
        [player play];
        return YES;
    } @catch (NSException *) {
        return NO;
    }
}
