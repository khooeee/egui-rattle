#import "Control.h"
#import "Painter.h"

typedef struct {
    uint32_t identifier, role, parent, row, flags;
    EGRect rect;
    const uint8_t *label;
    size_t label_length;
    const uint8_t *value;
    size_t value_length;
    double range[3];
} EGNode;

enum { Enabled = 1, Focused = 2, Expandable = 4, Expanded = 8, Ranged = 16 };

static NSAccessibilityRole roleName(uint32_t kind) {
    switch (kind) {
        case 2: return NSAccessibilityCheckBoxRole;
        case 3: return NSAccessibilityTextFieldRole;
        case 4: return NSAccessibilitySliderRole;
        case 5: return NSAccessibilityLinkRole;
        case 6: return NSAccessibilityRadioButtonRole;
        case 7: return NSAccessibilityTextAreaRole;
        case 8: return NSAccessibilityStaticTextRole;
        case 9: return NSAccessibilityPopUpButtonRole;
        case 10: return NSAccessibilityRadioButtonRole;
        case 11: return NSAccessibilityImageRole;
        case 13: return NSAccessibilityProgressIndicatorRole;
        case 14: return NSAccessibilityMenuItemRole;
        // AppKit has no constant for the role that web pages use.
        case 15: return @"AXHeading";
        case 35: return NSAccessibilityMenuRole;
        case 36: case 38: return NSAccessibilityListRole;
        case 39: return NSAccessibilityTabGroupRole;
        case 40: return NSAccessibilityToolbarRole;
        default: return kind < 32 ? NSAccessibilityButtonRole : NSAccessibilityGroupRole;
    }
}

static NSString *string(const uint8_t *bytes, size_t n) {
    return [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding];
}

// Keep existing objects alive across repaints for VoiceOver's navigation cursor.
static EGControl *element(EGView *view, NSNumber *key, const EGNode *n) {
    EGControl *control = view.controls[key];
    if (!control || ![control.accessibilityRole isEqual:roleName(n->role)]) {
        control = [EGControl new];
        control.view = view;
        control.accessibilityRole = roleName(n->role);
        control.accessibilityElement = YES;
        if (n->role == 10) control.accessibilitySubrole = NSAccessibilityTabButtonSubrole;
        if (n->role == 34) control.accessibilitySubrole = NSAccessibilityDialogSubrole;
    }
    control.place = NSMakeRect(n->rect.x, n->rect.y, n->rect.w, n->rect.h);
    control.accessibilityLabel = string(n->label, n->label_length);
    control.accessibilityEnabled = (n->flags & Enabled) != 0;
    control.group = n->parent;
    view.nextControls[key] = control;
    return control;
}

static NSNumber *groupKey(uint32_t group) { return @((1ull << 40) + group); }

// A group joins its parent with its first child, so the order of the screen
// is also the order for navigation.
static void attach(EGView *view, EGControl *child, uint32_t group) {
    EGControl *parent = group ? view.nextControls[groupKey(group)] : nil;
    if (!parent) {
        child.accessibilityParent = view;
        [view.nextChildren addObject:child];
        return;
    }
    if (!parent.gathered.count) attach(view, parent, parent.group);
    child.accessibilityParent = parent;
    [parent.gathered addObject:child];
}

void eg_access_begin(uint32_t identifier) {
    EGView *view = EGViewport(identifier);
    view.nextControls = [NSMutableDictionary dictionary];
    view.nextChildren = [NSMutableArray array];
    view.nextOrder = [NSMutableArray array];
}

void eg_access_group(uint32_t identifier, const EGNode *n) {
    EGView *view = EGViewport(identifier);
    if (view) element(view, groupKey(n->identifier), n).gathered = [NSMutableArray array];
}

void eg_access(uint32_t identifier, const EGNode *n) {
    EGView *view = EGViewport(identifier);
    if (!view) return;
    NSNumber *key = n->identifier ? @(n->identifier) : @(UINT32_MAX + (uint64_t)view.nextOrder.count + 1);
    EGControl *control = element(view, key, n);
    control.widget = n->identifier;
    control.expandable = (n->flags & Expandable) != 0;
    control.open = (n->flags & Expanded) != 0;
    control.ranged = (n->flags & Ranged) != 0;
    NSString *text = string(n->value, n->value_length);
    control.text = text;
    id value = text;
    if (control.ranged) {
        value = @(n->range[2]);
        control.accessibilityMinValue = isfinite(n->range[0]) ? @(n->range[0]) : nil;
        control.accessibilityMaxValue = isfinite(n->range[1]) ? @(n->range[1]) : nil;
    } else if (n->role == 2 || n->role == 6 || n->role == 10) value = @(text.intValue);
    BOOL changed = control.accessibilityValue && ![control.accessibilityValue isEqual:value];
    control.accessibilityValue = value;
    BOOL focused = (n->flags & Focused) != 0;
    BOOL gained = focused && !control.focused;
    control.focused = focused;
    // A clickable row precedes its cells. Link them for accessibility clients.
    control.accessibilityLinkedUIElements = nil;
    EGControl *owner = n->row ? view.nextControls[@(n->row)] : nil;
    if (owner && owner != control) {
        NSArray *linked = owner.accessibilityLinkedUIElements ?: @[];
        owner.accessibilityLinkedUIElements = [linked arrayByAddingObject:control];
    }
    attach(view, control, n->parent);
    [view.nextOrder addObject:control];
    if (gained) NSAccessibilityPostNotification(control, NSAccessibilityFocusedUIElementChangedNotification);
    if (changed) NSAccessibilityPostNotification(control, NSAccessibilityValueChangedNotification);
}

void eg_access_end(uint32_t identifier) {
    EGView *view = EGViewport(identifier);
    BOOL changed = ![view.accessibilityChildren isEqualToArray:view.nextChildren];
    for (EGControl *control in view.nextControls.allValues) {
        if (!control.gathered) continue;
        changed |= ![control.accessibilityChildren isEqualToArray:control.gathered];
        control.accessibilityChildren = control.gathered;
        control.gathered = nil;
    }
    view.controls = view.nextControls;
    view.controlOrder = view.nextOrder;
    view.accessibilityChildren = view.nextChildren;
    view.nextControls = nil;
    view.nextChildren = nil;
    view.nextOrder = nil;
    if (changed) NSAccessibilityPostNotification(view, NSAccessibilityLayoutChangedNotification);
}

void eg_announce(uint32_t identifier, const uint8_t *bytes, size_t n, uint32_t urgent) {
    NSAccessibilityPriorityLevel level = urgent ? NSAccessibilityPriorityHigh : NSAccessibilityPriorityMedium;
    NSAccessibilityPostNotificationWithUserInfo(EGViewport(identifier).window ?: (id)NSApp,
        NSAccessibilityAnnouncementRequestedNotification,
        @{NSAccessibilityAnnouncementKey: string(bytes, n) ?: @"", NSAccessibilityPriorityKey: @(level)});
}

@implementation EGView (Accessibility)
- (id)accessibilityFocusedUIElement {
    for (EGControl *control in self.controlOrder) if (control.focused) return control;
    return self;
}
- (id)accessibilityHitTest:(NSPoint)point {
    for (EGControl *control in self.controlOrder.reverseObjectEnumerator)
        if (NSPointInRect(point, control.accessibilityFrame)) return control;
    return self;
}
@end
