#import "FPScreenController.h"

@interface FPSearchController : FPScreenController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate, FPPagerDelegate> {
    UIView *_searchCard;
    UITextField *_field;
    FPPillButton *_submit;
    UITableView *_table;
    FPPager *_pager;
    FPForumPage *_page;
    NSString *_query;
    NSString *_resultQuery;
    NSInteger _pageIndex;
    NSInteger _requestedIndex;
    BOOL _loading;
    NSUInteger _serial;
}
@end
