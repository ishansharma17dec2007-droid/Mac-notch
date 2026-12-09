#import <Foundation/NSObject.h>
#import <Foundation/NSGeometry.h>
#import <Foundation/NSNotification.h>
#import <AppKit/AppKitDefines.h>
#import <AppKit/NSColorSpace.h>
#import <AppKit/NSColorList.h>
#import <AppKit/NSAppearance.h>
#import <AppKit/NSPasteboard.h>
#import <CoreGraphics/CGColor.h>

@class NSImage, NSColorSpace, NSDisplay, NSPasteboard;

NS_HEADER_AUDIT_BEGIN(nullability, sendability)

typedef NS_ENUM(NSInteger, NSColorType) {
    NSColorTypeComponentBased,
    NSColorTypePattern,
    NSColorTypeCatalog
} API_AVAILABLE(macos(10.13));

APPKIT_EXTERN NSNotificationName const NSSystemColorsDidChangeNotification;

@interface NSColor : NSObject <NSCopying, NSSecureCoding, NSPasteboardReading, NSPasteboardWriting>

- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;

+ (nullable NSColor *)colorNamed:(NSColorName)name API_AVAILABLE(macos(10.13));
+ (nullable NSColor *)colorNamed:(NSColorName)name bundle:(nullable NSBundle *)bundle API_AVAILABLE(macos(10.13));

+ (NSColor *)colorWithColorSpace:(NSColorSpace *)space components:(const CGFloat *)components count:(NSInteger)numberOfComponents;
+ (NSColor *)colorWithSRGBRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha;
+ (NSColor *)colorWithDisplayP3Red:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha API_AVAILABLE(macos(10.12));
+ (NSColor *)colorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha API_AVAILABLE(macos(10.9));
+ (NSColor *)colorWithHue:(CGFloat)hue saturation:(CGFloat)saturation brightness:(CGFloat)brightness alpha:(CGFloat)alpha API_AVAILABLE(macos(10.9));
+ (NSColor *)colorWithWhite:(CGFloat)white alpha:(CGFloat)alpha API_AVAILABLE(macos(10.9));
+ (nullable NSColor *)colorWithCGColor:(CGColorRef)cgColor API_AVAILABLE(macos(10.8));
+ (NSColor *)colorWithPatternImage:(NSImage *)image;

@property (class, readonly, strong) NSColor *blackColor;
@property (class, readonly, strong) NSColor *darkGrayColor;
@property (class, readonly, strong) NSColor *lightGrayColor;
@property (class, readonly, strong) NSColor *whiteColor;
@property (class, readonly, strong) NSColor *grayColor;
@property (class, readonly, strong) NSColor *redColor;
@property (class, readonly, strong) NSColor *greenColor;
@property (class, readonly, strong) NSColor *blueColor;
@property (class, readonly, strong) NSColor *cyanColor;
@property (class, readonly, strong) NSColor *yellowColor;
@property (class, readonly, strong) NSColor *magentaColor;
@property (class, readonly, strong) NSColor *orangeColor;
@property (class, readonly, strong) NSColor *purpleColor;
@property (class, readonly, strong) NSColor *brownColor;
@property (class, readonly, strong) NSColor *clearColor;

@property (class, readonly, strong) NSColor *labelColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *secondaryLabelColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *tertiaryLabelColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *quaternaryLabelColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *quinaryLabelColor API_AVAILABLE(macos(11.0));
@property (class, readonly, strong) NSColor *linkColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *placeholderTextColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *windowFrameTextColor;
@property (class, readonly, strong) NSColor *selectedMenuItemTextColor;
@property (class, readonly, strong) NSColor *alternateSelectedControlTextColor;
@property (class, readonly, strong) NSColor *headerTextColor;
@property (class, readonly, strong) NSColor *separatorColor API_AVAILABLE(macos(10.14));
@property (class, readonly, strong) NSColor *gridColor;
@property (class, readonly, strong) NSColor *windowBackgroundColor;
@property (class, readonly, strong) NSColor *underPageBackgroundColor API_AVAILABLE(macos(10.8));
@property (class, readonly, strong) NSColor *controlBackgroundColor;
@property (class, readonly, strong) NSColor *selectedContentBackgroundColor API_AVAILABLE(macos(10.14));
@property (class, readonly, strong) NSColor *unemphasizedSelectedContentBackgroundColor API_AVAILABLE(macos(10.14));
@property (class, readonly, strong) NSColor *findHighlightColor API_AVAILABLE(macos(10.13));
@property (class, readonly, strong) NSColor *textColor;
@property (class, readonly, strong) NSColor *textBackgroundColor;
@property (class, readonly, strong) NSColor *textInsertionPointColor API_AVAILABLE(macos(26.0));
@property (class, readonly, strong) NSColor *selectedTextColor;
@property (class, readonly, strong) NSColor *selectedTextBackgroundColor;
@property (class, readonly, strong) NSColor *unemphasizedSelectedTextColor API_AVAILABLE(macos(10.14));
@property (class, readonly, strong) NSColor *unemphasizedSelectedTextBackgroundColor API_AVAILABLE(macos(10.14));
@property (class, readonly, strong) NSColor *controlColor;
@property (class, readonly, strong) NSColor *controlTextColor;
@property (class, readonly, strong) NSColor *selectedControlColor;
@property (class, readonly, strong) NSColor *selectedControlTextColor;
@property (class, readonly, strong) NSColor *disabledControlTextColor;
@property (class, readonly, strong) NSColor *keyboardFocusIndicatorColor;
@property (class, readonly, strong) NSColor *scrubberTexturedBackgroundColor API_AVAILABLE(macos(10.12.2));
@property (class, readonly, strong) NSColor *systemRedColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemGreenColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemBlueColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemOrangeColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemYellowColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemBrownColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemPinkColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemPurpleColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemGrayColor API_AVAILABLE(macos(10.10));
@property (class, readonly, strong) NSColor *systemTealColor API_AVAILABLE(macos(10.12));
@property (class, readonly, strong) NSColor *systemIndigoColor API_AVAILABLE(macos(10.15));
@property (class, readonly, strong) NSColor *systemMintColor API_AVAILABLE(macos(10.12));
@property (class, readonly, strong) NSColor *systemCyanColor API_AVAILABLE(macos(12.0));
@property (class, readonly, strong) NSColor *controlAccentColor API_AVAILABLE(macos(10.14));
@property (class, readonly, strong) NSColor *alternateSelectedControlColor;
@property (class, readonly, strong) NSColor *controlDarkShadowColor;
@property (class, readonly, strong) NSColor *controlHighlightColor;
@property (class, readonly, strong) NSColor *controlLightHighlightColor;
@property (class, readonly, strong) NSColor *controlShadowColor;
@property (class, readonly, strong) NSColor *headerColor;
@property (class, readonly, strong) NSColor *highlightColor;
@property (class, readonly, strong) NSColor *knobColor;
@property (class, readonly, strong) NSColor *scrollBarColor;
@property (class, readonly, strong) NSColor *secondarySelectedControlColor;
@property (class, readonly, strong) NSColor *selectedKnobColor;
@property (class, readonly, strong) NSColor *selectedMenuItemColor;
@property (class, readonly, strong) NSColor *shadowColor;
@property (class, readonly, strong) NSColor *windowFrameColor;

@property (readonly) NSColorType type API_AVAILABLE(macos(10.13));
- (nullable NSColor *)colorUsingType:(NSColorType)type API_AVAILABLE(macos(10.13));
- (nullable NSColor *)colorUsingColorSpace:(NSColorSpace *)space;

@property (readonly) CGFloat redComponent;
@property (readonly) CGFloat greenComponent;
@property (readonly) CGFloat blueComponent;
@property (readonly) CGFloat alphaComponent;
@property (readonly) CGFloat whiteComponent;
@property (readonly) CGFloat hueComponent;
@property (readonly) CGFloat saturationComponent;
@property (readonly) CGFloat brightnessComponent;
@property (readonly, strong) NSColorSpace *colorSpace;
@property (readonly) CGColorRef CGColor NS_RETURNS_INNER_POINTER API_AVAILABLE(macos(10.8));

- (NSColor *)colorWithAlphaComponent:(CGFloat)alpha;
- (nullable NSColor *)blendedColorWithFraction:(CGFloat)fraction ofColor:(NSColor *)color;
- (NSColor *)highlightWithLevel:(CGFloat)val;
- (NSColor *)shadowWithLevel:(CGFloat)val;

- (void)set;
- (void)setFill;
- (void)setStroke;

@end

NS_HEADER_AUDIT_END(nullability, sendability)
