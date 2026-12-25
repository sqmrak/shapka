#import "FPSearchController.h"
#import "FPListKit.h"
#include "fp_forum.h"
#import <QuartzCore/QuartzCore.h>

#define SEARCH_PAGE_SIZE 30

@implementation FPSearchController

- (void)dealloc
{
    _table.delegate = nil;
    _table.dataSource = nil;
    _field.delegate = nil;
    _pager.delegate = nil;
    [_searchCard release]; [_field release]; [_submit release]; [_table release]; [_pager release];
    [_page release]; [_query release]; [_resultQuery release];
    [super dealloc];
}

- (void)loadView
{
    [super loadView];
    self.appBar.title = @"Поиск";
    self.appBar.subtitle = @"Темы форума";
    _searchCard = [[UIView alloc] init];
    _searchCard.layer.cornerRadius = 20;
    [self.contentView addSubview:_searchCard];
    _field = [[UITextField alloc] init];
    _field.placeholder = @"Название темы";
    _field.font = FPFont(16, 0, NO);
    _field.clearButtonMode = UITextFieldViewModeWhileEditing;
    _field.returnKeyType = UIReturnKeySearch;
    _field.delegate = self;
    _field.autocorrectionType = UITextAutocorrectionTypeNo;
    [_searchCard addSubview:_field];
    _submit = [[FPPillButton alloc] init];
    [_submit setTitle:@"Найти" forState:UIControlStateNormal];
    [_submit addTarget:self action:@selector(submit) forControlEvents:UIControlEventTouchUpInside];
    [_searchCard addSubview:_submit];
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.delegate = self;
    _table.dataSource = self;
    _table.separatorStyle = UITableViewCellSeparatorStyleNone;
    _table.backgroundColor = [UIColor clearColor];
    [self.contentView insertSubview:_table belowSubview:self.stateView];
    _pager = [[FPPager alloc] init];
    _pager.delegate = self;
    _pager.hidden = YES;
    [self.contentView addSubview:_pager];
    [self installPageSwipeOn:_table];
    [self themeDidChange];
    [self.stateView showMessage:@"Введите название, чтобы найти тему" retry:NO];
    [self.contentView bringSubviewToFront:_searchCard];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [_field resignFirstResponder];
    [super viewWillDisappear:animated];
}

- (void)themeDidChange
{
    _searchCard.backgroundColor = FPColor(FPRoleContainer);
    _field.textColor = FPColor(FPRoleOnSurface);
    _field.keyboardAppearance = FPThemeIsDark() ? UIKeyboardAppearanceAlert : UIKeyboardAppearanceDefault;
    [_submit applyTheme];
    [_pager applyTheme];
    [_table reloadData];
}

- (void)layoutContent
{
    CGRect b = self.contentView.bounds;
    UIEdgeInsets safe = FPSafeInsets(self.view);
    CGFloat inset = FPColumnInset(b.size.width, safe);
    CGFloat barHeight = 64;
    CGFloat pagerHeight = _pager.hidden ? 0 : [FPPager contentHeight] + safe.bottom;
    _searchCard.frame = CGRectMake(inset, 8, MAX(0, b.size.width - 2 * inset), 52);
    _submit.frame = CGRectMake(MAX(0, _searchCard.bounds.size.width - 82), 6, 76, 40);
    _field.frame = CGRectMake(16, 0, MAX(0, _searchCard.bounds.size.width - 106), 52);
    _table.frame = CGRectMake(0, barHeight, b.size.width, MAX(0, b.size.height - barHeight - pagerHeight));
    _table.contentInset = UIEdgeInsetsMake(0, 0, pagerHeight ? 8 : safe.bottom + 16, 0);
    _pager.frame = CGRectMake(0, b.size.height - pagerHeight, b.size.width, pagerHeight);
    _pager.bottomInset = safe.bottom;
    self.stateView.frame = _table.frame;
}

- (BOOL)textFieldShouldReturn:(UITextField *)field
{
    (void)field;
    [self submit];
    return YES;
}

- (void)submit
{
    NSString *text = [_field.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![text length]) { [self showToast:@"Введите название темы"]; return; }
    [_field resignFirstResponder];
    [_query release];
    _query = [text copy];
    [self loadPage:0];
}

- (NSInteger)pageCount
{
    long long count = _page.topicTotal;
    if (count > 10000) count = 10000;
    return count > 0 ? (NSInteger)((count + SEARCH_PAGE_SIZE - 1) / SEARCH_PAGE_SIZE) : 1;
}

- (void)loadPage:(NSInteger)index
{
    NSUInteger serial = ++_serial;
    _loading = YES;
    _requestedIndex = index;
    if (_page) FPAnimate(0.2, ^{ _table.alpha = 0.5f; }, nil);
    else [self.stateView showLoading];
    [self.api searchTopics:_query offset:index * SEARCH_PAGE_SIZE completion:^(id result, NSError *error) {
        if (serial != _serial) return;
        _loading = NO;
        FPAnimate(0.2, ^{ _table.alpha = 1; }, nil);
        if (error) {
            if (_page) [self showToast:[error localizedDescription]];
            else [self.stateView showMessage:[error localizedDescription] retry:YES];
            return;
        }
        [_page release];
        _page = [result retain];
        _pageIndex = index;
        [_resultQuery release];
        _resultQuery = [_query copy];
        self.appBar.subtitle = [NSString stringWithFormat:@"Найдено: %lld", _page.topicTotal];
        self.stateView.hidden = YES;
        if (![_page.topics count]) [self.stateView showMessage:@"Темы не найдены" retry:NO];
        _pager.hidden = [self pageCount] < 2;
        [_pager setPage:index count:[self pageCount]];
        [_table reloadData];
        [_table setContentOffset:CGPointZero animated:NO];
        if (!FPReduceMotionEnabled()) {
            _table.transform = CGAffineTransformMakeTranslation(0, 12);
            _table.alpha = 0;
            FPAnimate(0.3, ^{ _table.transform = CGAffineTransformIdentity; _table.alpha = 1; }, nil);
        }
        [self.view setNeedsLayout];
    }];
}

- (void)reloadFromUser { if ([_query length]) [self loadPage:_requestedIndex]; }
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { (void)table; (void)section; return (NSInteger)[_page.topics count]; }
- (CGFloat)tableView:(UITableView *)table heightForRowAtIndexPath:(NSIndexPath *)path
{
    FPTopicEntry *topic = [_page.topics objectAtIndex:(NSUInteger)path.row];
    return [FPRowView heightForKind:FPRowTopic title:topic.title subtitle:topic.summary width:table.bounds.size.width sideInset:FPColumnInset(table.bounds.size.width, FPSafeInsets(self.view))];
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path
{
    FPListCell *cell = (FPListCell *)[table dequeueReusableCellWithIdentifier:@"search"];
    if (!cell) cell = [[[FPListCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"search"] autorelease];
    FPTopicEntry *topic = [_page.topics objectAtIndex:(NSUInteger)path.row];
    FPRowView *row = cell.row;
    row.kind = FPRowTopic;
    row.position = [_page.topics count] == 1 ? FPRowSingle : (path.row == 0 ? FPRowTop : ((NSUInteger)path.row + 1 == [_page.topics count] ? FPRowBottom : FPRowMiddle));
    row.title = topic.title;
    row.subtitle = topic.summary;
    row.meta = [topic.lastUser length] ? [NSString stringWithFormat:@"%@ · %@", topic.lastUser, FPFormatDate(topic.date)] : FPFormatDate(topic.date);
    row.badge = [NSString stringWithFormat:@"%lld", topic.posts];
    row.unread = (topic.flags & FP_TOPIC_UNREAD) != 0;
    row.dimmed = (topic.flags & FP_TOPIC_CLOSED) != 0;
    row.sideInset = FPColumnInset(table.bounds.size.width, FPSafeInsets(self.view));
    [row setNeedsDisplay];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path
{
    FPTopicEntry *topic = [_page.topics objectAtIndex:(NSUInteger)path.row];
    [table deselectRowAtIndexPath:path animated:YES];
    [self openTopic:topic.topicId title:topic.title offset:-1];
}
- (void)pagerDidSelectPrevious:(FPPager *)pager { (void)pager; if (!_loading && [_query isEqualToString:_resultQuery] && _pageIndex > 0) [self loadPage:_pageIndex - 1]; }
- (void)pagerDidSelectNext:(FPPager *)pager { (void)pager; if (!_loading && [_query isEqualToString:_resultQuery] && _pageIndex + 1 < [self pageCount]) [self loadPage:_pageIndex + 1]; }
- (void)pagerDidSelectJump:(FPPager *)pager
{
    (void)pager;
    if (_loading || ![_query isEqualToString:_resultQuery]) return;
    [FPDialog presentInView:self.view title:@"Перейти к странице" message:[NSString stringWithFormat:@"От 1 до %ld", (long)[self pageCount]] fieldText:[NSString stringWithFormat:@"%ld", (long)_pageIndex + 1] numeric:YES confirm:@"Перейти" handler:^(NSString *text) {
        NSInteger target = [text integerValue];
        if (target < 1 || target > [self pageCount]) { [self showToast:@"Такой страницы нет"]; return; }
        [self loadPage:target - 1];
    }];
}
- (void)pageSwipedBy:(NSInteger)direction
{
    NSInteger next = _pageIndex + direction;
    if (!_loading && [_query isEqualToString:_resultQuery] && _page && next >= 0 && next < [self pageCount]) [self loadPage:next];
}
@end
