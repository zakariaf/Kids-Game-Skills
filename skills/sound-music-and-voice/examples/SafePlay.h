#import <AVFAudio/AVFAudio.h>

/// `[player play]`, or NO where it throws. When the sound hardware stalls at that moment (a phone call,
/// headphones pulled out, a player whose engine is not running), AVFAudio raises an Objective-C exception.
/// Swift cannot catch it and it would end the game. Expose this header through the bridging header.
BOOL SafePlay(AVAudioPlayerNode *_Nonnull player);
