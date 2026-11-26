#import "Panel.h"
static NSString *const sessionsSQL=
 @"WITH a AS (SELECT t,pct,state,CASE WHEN state IN (2,3,4) THEN 1 WHEN state=1 THEN 0 ELSE -1 END mode FROM samples), "
 "b AS (SELECT *,lag(t) OVER(ORDER BY t) prev,lag(mode) OVER(ORDER BY t) prior FROM a),"
 "c AS (SELECT *,sum(CASE WHEN prev IS NULL OR t-prev>900 OR prior!=mode THEN 1 ELSE 0 END) OVER(ORDER BY t ROWS UNBOUNDED PRECEDING) span FROM b) "
 "SELECT min(t) start,max(t) finish,count(*) n,min(pct) l,max(pct) h FROM c WHERE mode=? GROUP BY span ORDER BY finish DESC LIMIT 200";
@implementation BGPanel (History)
- (void)historyPage:(NSDictionary *)c{
    __weak BGPanel *w=self;NSString *page=self.page;BGStore *db=BGStore.shared;
    if([page isEqual:@"History"]){
        [self row:@"Interactive charts" value:BGL(@"24 hours · 7, 30, 90 days · All") action:^{[w.navigationController pushViewController:[BGChartController new] animated:YES];}];
        [self link:@"Charging sessions"];[self link:@"Discharging sessions"];[self link:@"Foreground ranking"];[self link:@"Alert history"];
        [self section:@"Export observations"];for(NSString *format in @[@"CSV",@"JSON"])[self row:format value:nil action:^{
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{NSURL *url=[db exportJSON:[format isEqual:@"JSON"] error:nil];dispatch_async(dispatch_get_main_queue(),^{[w share:url remove:YES];});});
        }];
    }else if([page hasSuffix:@"sessions"]){
        BOOL charging=[page isEqual:@"Charging sessions"];NSArray *rows=[db rows:sessionsSQL args:@[@(charging)]];
        NSDictionary *avg=[db rows:@"SELECT AVG(ma) ma,AVG(rate) rate FROM samples WHERE state=?" args:@[@(charging?BGCharging:BGUnplugged)]].firstObject;
        [self row:@"Mean reported current" value:BGFormat(avg[@"ma"],@" mA",0) action:nil];
        [self row:@"Mean recent rate" value:BGFormat(avg[@"rate"],BGL(@" %/h"),1) action:nil];[self section:@"Observed sessions"];
        if(!rows.count)[self row:@"No observations yet" value:nil action:nil];
        for(NSDictionary *r in rows){NSString *detail=[NSString stringWithFormat:@"%@ · %@ – %@",BGStamp(r[@"finish"]),BGFormat(r[@"l"],@"%",0),BGFormat(r[@"h"],@"%",0)];
            [self row:BGStamp(r[@"start"]) value:detail action:nil];}
    }else{
        NSArray *rows=[db rows:@"SELECT t,message FROM events WHERE kind=? ORDER BY t DESC LIMIT 200" args:@[[page isEqual:@"Alert history"]?@"alert":@"diagnostic"]];
        if(!rows.count)[self row:@"No observations yet" value:nil action:nil];
        for(NSDictionary *r in rows)[self row:r[@"message"] value:BGStamp(r[@"t"]) action:nil];
    }
}
@end

@interface BGPlot:UIView
@property(nonatomic,strong) NSArray *points;
@property(nonatomic,copy) NSString *unit;
@property(nonatomic) double start,finish,widthSeconds;
@property(nonatomic,copy) void(^pointSelected)(NSString *);
@end
@implementation BGPlot
- (instancetype)initWithFrame:(CGRect)r{if((self=[super initWithFrame:r])){
    self.backgroundColor=UIColor.secondarySystemGroupedBackgroundColor;self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitAdjustable;
    UIPanGestureRecognizer *pan=[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(select:)];
    [self addGestureRecognizer:pan];[self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(select:)]];
}return self;}
- (void)select:(UIGestureRecognizer *)g{
    if(!self.points.count)return;double x=(([g locationInView:self].x-16)/MAX(1,self.bounds.size.width-32));
    double t=self.start+x*(self.finish-self.start),best=DBL_MAX;NSDictionary *point=nil;
    for(NSDictionary *p in self.points){double d=fabs(t-[p[@"t"] doubleValue]);if(d<best){best=d;point=p;}}
    [self report:point];
}
- (void)report:(NSDictionary *)p{if(!p)return;NSString *label=[NSString stringWithFormat:@"%@ · %@",BGStamp(p[@"t"]),BGFormat(p[@"v"],self.unit,1)];self.accessibilityValue=label;if(self.pointSelected)self.pointSelected(label);}
- (void)accessibilityIncrement{[self moveSelectionBy:1];}
- (void)accessibilityDecrement{[self moveSelectionBy:-1];}
- (void)moveSelectionBy:(int)d{
    NSInteger i=self.tag+d;if(self.points.count){i=MAX(0,MIN(i,(NSInteger)self.points.count-1));self.tag=i;[self report:self.points[i]];}
}
- (void)drawRect:(CGRect)rect{
    if(!self.points.count)return;CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    double lo=DBL_MAX,hi=-DBL_MAX;
    for(NSDictionary *p in self.points){lo=fmin(lo,[p[@"v"] doubleValue]);hi=fmax(hi,[p[@"v"] doubleValue]);}
    if(hi==lo){hi+=0.5;lo-=0.5;}
    CGContextRef g=UIGraphicsGetCurrentContext();NSDictionary *attr=@{NSFontAttributeName:[UIFont preferredFontForTextStyle:UIFontTextStyleCaption2],NSForegroundColorAttributeName:UIColor.secondaryLabelColor};
    for(int i=0;i<3;i++){CGFloat y=26+(h-56)*i/2;
        CGContextSetStrokeColorWithColor(g,UIColor.separatorColor.CGColor);CGContextSetLineWidth(g,0.5);CGContextMoveToPoint(g,15,y);CGContextAddLineToPoint(g,w-15,y);CGContextStrokePath(g);
        [BGFormat(@(hi-(hi-lo)*i/2),self.unit,1) drawAtPoint:CGPointMake(16,y-15) withAttributes:attr];
    }
    UIBezierPath *line=[UIBezierPath bezierPath];line.lineWidth=2;double prev=-INFINITY;
    [UIColor.systemTealColor setFill];[UIColor.systemTealColor setStroke];
    for(NSDictionary *p in self.points){
        double t=[p[@"t"] doubleValue];CGPoint pt=CGPointMake(16+(w-32)*(t-self.start)/MAX(1,self.finish-self.start),26+(h-56)*(hi-[p[@"v"] doubleValue])/(hi-lo));
        if(t-prev<=MAX(180,self.widthSeconds*1.8))[line addLineToPoint:pt];else [line moveToPoint:pt];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(pt.x-1.8,pt.y-1.8,3.6,3.6)] fill];prev=t;
    }[UIColor.systemTealColor setStroke];[line stroke];
}
@end
@implementation BGChartController {BGPlot *_plot;UILabel *_value,*_dates;UISegmentedControl *_period;UIButton *_metric;NSInteger _selected;NSInteger _request;}
- (NSArray *)metrics{return @[
    @[@"Battery level",@"pct",@"%"],@[@"Battery temperature",@"temp",@" °C"],@[@"Battery current",@"ma",@" mA"],@[@"Net battery power",@"watts",@" W"],
    @[@"Estimated battery health",@"health",@"%"],@[@"Cycle count",@"cycles",@""],@[@"Charging observations",@"charge",@"%"],@[@"Discharging observations",@"drain",@"%"],@[@"Selected apps: observed foreground",@"activity",BGL(@" min")]];}
- (void)viewDidLoad{
    [super viewDidLoad];self.title=BGL(@"Interactive charts");self.view.backgroundColor=UIColor.systemGroupedBackgroundColor;
    _period=[[UISegmentedControl alloc] initWithItems:@[BGL(@"24h"),BGL(@"7d"),BGL(@"30d"),BGL(@"90d"),BGL(@"All")]];_period.selectedSegmentIndex=0;[_period addTarget:self action:@selector(loadChart) forControlEvents:UIControlEventValueChanged];
    _metric=[UIButton buttonWithType:UIButtonTypeSystem];NSMutableArray *actions=[NSMutableArray array];__weak BGChartController *weakSelf=self;
    [self.metrics enumerateObjectsUsingBlock:^(NSArray *m,NSUInteger i,BOOL *stop){[actions addObject:[UIAction actionWithTitle:BGL(m[0]) image:nil identifier:nil handler:^(UIAction *a){BGChartController *s=weakSelf;if(s){s->_selected=i;[s loadChart];}}]];}];
    _metric.menu=[UIMenu menuWithChildren:actions];_metric.showsMenuAsPrimaryAction=YES;_metric.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;
    _plot=[BGPlot new];_plot.layer.cornerRadius=15;_plot.clipsToBounds=YES;
    _value=[UILabel new];_value.numberOfLines=0;_value.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    _dates=[UILabel new];_dates.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];_dates.numberOfLines=0;_dates.textColor=UIColor.secondaryLabelColor;
    _plot.pointSelected=^(NSString *v){BGChartController *s=weakSelf;if(s)s->_value.text=v;};
    UIStackView *stack=[[UIStackView alloc] initWithArrangedSubviews:@[_period,_metric,_plot,_dates,_value]];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=12;stack.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:stack];
    UILayoutGuide *g=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[[stack.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:16],[stack.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-16],[stack.topAnchor constraintEqualToAnchor:g.topAnchor constant:12],[_plot.heightAnchor constraintEqualToAnchor:g.heightAnchor multiplier:0.42]]];[self loadChart];
}
- (void)loadChart{
    NSInteger request=++_request,period=_period.selectedSegmentIndex;NSArray *m=self.metrics[_selected];NSString *key=m[1];
    [_metric setTitle:[BGL(m[0]) stringByAppendingString:@"  ▾"] forState:UIControlStateNormal];_value.text=BGL(@"Loading");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        BGStore *db=BGStore.shared;double end=NSDate.date.timeIntervalSince1970;
        int days=[@[@1,@7,@30,@90,@0][period] intValue];BOOL activity=[key isEqual:@"activity"];
        NSString *table=activity?@"activity":@"samples";double start=days?end-86400.0*days:[[[db rows:[NSString stringWithFormat:@"SELECT MIN(t) t FROM %@",table] args:@[]] firstObject][@"t"] doubleValue];
        if(start<=0)start=end-86400;
        double width=MAX(1,ceil((end-start)/160));
        NSString *field=([key isEqual:@"charge"]||[key isEqual:@"drain"])?@"pct":key;
        NSString *filter=[key isEqual:@"charge"]?@" AND state IN (2,3,4)":[key isEqual:@"drain"]?@" AND state=1":@"";
        NSString *expr=activity?@"SUM(seconds)/60.0":[NSString stringWithFormat:@"AVG(%@)",field];
        NSString *sql=[NSString stringWithFormat:@"SELECT AVG(t) t,%@ v FROM %@ WHERE t>=? AND t<=? %@ GROUP BY CAST((t-?)/? AS INTEGER) HAVING v IS NOT NULL ORDER BY t",expr,table,filter];
        NSArray *points=[db rows:sql args:@[@(start),@(end),@(start),@(width)]];
        dispatch_async(dispatch_get_main_queue(),^{if(request!=self->_request)return;
            self->_plot.points=points;self->_plot.unit=m[2];self->_plot.start=start;self->_plot.finish=end;self->_plot.widthSeconds=width;self->_plot.tag=0;
            self->_plot.accessibilityLabel=BGL(m[0]);[self->_plot setNeedsDisplay];self->_dates.text=[NSString stringWithFormat:@"%@ — %@",BGStamp(@(start)),BGStamp(@(end))];
            self->_value.text=BGL(points.count?@"Touch the chart to inspect an interval.":@"No observations in this period");
        });
    });
}
@end
