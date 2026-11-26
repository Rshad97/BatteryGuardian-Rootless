#import "BG.h"
#import <sqlite3.h>
#import <sys/stat.h>
#import <errno.h>
#import <unistd.h>

static const char *schema =
#include "Schema.inc"
;
static BOOL bindArgs(sqlite3_stmt *s, NSArray *args){
    if(sqlite3_bind_parameter_count(s)!=(int)args.count) return NO;
    for(NSUInteger i=0;i<args.count;i++){
        id o=args[i]; int n=(int)i+1, rc;
        if(o==NSNull.null) rc=sqlite3_bind_null(s,n);
        else if([o isKindOfClass:NSNumber.class]) rc=sqlite3_bind_double(s,n,[o doubleValue]);
        else if([o isKindOfClass:NSString.class]) rc=sqlite3_bind_text(s,n,[o UTF8String],-1,SQLITE_TRANSIENT);
        else if([o isKindOfClass:NSData.class]) rc=sqlite3_bind_blob(s,n,[o bytes],(int)[o length],SQLITE_TRANSIENT);
        else return NO;
        if(rc!=SQLITE_OK)return NO;
    }
    return YES;
}
static id column(sqlite3_stmt *s,int i){
    switch(sqlite3_column_type(s,i)){
        case SQLITE_INTEGER:return @(sqlite3_column_int64(s,i));
        case SQLITE_FLOAT:return @(sqlite3_column_double(s,i));
        case SQLITE_TEXT:{const char *p=(const char *)sqlite3_column_text(s,i);return p?[NSString stringWithUTF8String:p]:nil;}
        case SQLITE_BLOB:return [NSData dataWithBytes:sqlite3_column_blob(s,i) length:sqlite3_column_bytes(s,i)];
        default:return nil;
    }
}
static BOOL output(NSOutputStream *s, NSData *data){
    if(!data)return NO;
    const uint8_t *bytes=data.bytes;
    for(NSUInteger i=0;i<data.length;){
        NSInteger n=[s write:bytes+i maxLength:data.length-i];
        if(n<=0)return NO;
        i+=(NSUInteger)n;
    }
    return YES;
}
static NSData *utf(NSString *s){return [s dataUsingEncoding:NSUTF8StringEncoding];}
static NSString *csv(id value){
    NSString *s=[value description] ?: @"";
    if([value isKindOfClass:NSString.class] && s.length && [@"=+-@\t\r" containsString:[s substringToIndex:1]])
        s=[@"'" stringByAppendingString:s];
    return [NSString stringWithFormat:@"\"%@\"",[s stringByReplacingOccurrencesOfString:@"\"" withString:@"\"\""]];
}
@implementation BGStore { sqlite3 *_db; }
+ (instancetype)shared { static BGStore *s; static dispatch_once_t once; dispatch_once(&once,^{s=[self new];});return s; }
- (instancetype)init{
    if(!(self=[super init]))return nil;
    NSString *path=BGDirectory();
    if(mkdir(path.fileSystemRepresentation,0700)!=0 && errno!=EEXIST)return self;
    struct stat info;
    if(lstat(path.fileSystemRepresentation,&info) || !S_ISDIR(info.st_mode) || info.st_uid!=getuid())return self;
    NSString *file=[path stringByAppendingPathComponent:@"history.sqlite"];
    if(sqlite3_open_v2(file.fileSystemRepresentation,&_db,SQLITE_OPEN_READWRITE|SQLITE_OPEN_CREATE|SQLITE_OPEN_FULLMUTEX,NULL)!=SQLITE_OK)goto fail;
    sqlite3_busy_timeout(_db,750);
    if(sqlite3_exec(_db,"PRAGMA journal_mode=WAL; PRAGMA synchronous=NORMAL; PRAGMA wal_autocheckpoint=128;",NULL,NULL,NULL)!=SQLITE_OK)goto fail;
    if([[[self rows:@"PRAGMA user_version" args:@[]] firstObject][@"user_version"] integerValue]>1)goto fail;
    if(![self transaction:^BOOL{ return sqlite3_exec(self->_db,schema,NULL,NULL,NULL)==SQLITE_OK; }])goto fail;
    return self;
fail:
    sqlite3_close(_db); _db=NULL; return self;
}
- (void)dealloc{if(_db)sqlite3_close_v2(_db);}
- (BOOL)available{return _db!=NULL;}
- (NSArray *)rows:(NSString *)sql args:(NSArray *)args{
    @synchronized(self){
        NSMutableArray *out=[NSMutableArray array]; sqlite3_stmt *s=NULL;
        if(_db && sqlite3_prepare_v2(_db,sql.UTF8String,-1,&s,NULL)==SQLITE_OK && bindArgs(s,args)){
            while(sqlite3_step(s)==SQLITE_ROW){
                NSMutableDictionary *r=[NSMutableDictionary dictionary];
                for(int i=0;i<sqlite3_column_count(s);i++){
                    id v=column(s,i); if(v) r[@(sqlite3_column_name(s,i))]=v;
                }
                [out addObject:r];
            }
        }
        sqlite3_finalize(s); return out;
    }
}
- (BOOL)exec:(NSString *)sql args:(NSArray *)args{
    @synchronized(self){
        sqlite3_stmt *s=NULL;
        BOOL ok=_db && sqlite3_prepare_v2(_db,sql.UTF8String,-1,&s,NULL)==SQLITE_OK && bindArgs(s,args) && sqlite3_step(s)==SQLITE_DONE;
        sqlite3_finalize(s); return ok;
    }
}
- (BOOL)transaction:(BOOL(^)(void))body{
    @synchronized(self){
        if(!_db || sqlite3_exec(_db,"BEGIN IMMEDIATE",NULL,NULL,NULL)!=SQLITE_OK)return NO;
        BOOL ok=NO;
        @try {ok=body() && sqlite3_exec(_db,"COMMIT",NULL,NULL,NULL)==SQLITE_OK;}
        @finally {if(!ok)sqlite3_exec(_db,"ROLLBACK",NULL,NULL,NULL);}
        return ok;
    }
}
- (id)value:(NSString *)key{
    NSData *d=[self rows:@"SELECT v FROM kv WHERE k=?" args:@[key]].firstObject[@"v"];
    return d?[NSPropertyListSerialization propertyListWithData:d options:NSPropertyListImmutable format:NULL error:nil]:nil;
}
- (BOOL)put:(id)value key:(NSString *)key{
    if(!value)return [self exec:@"DELETE FROM kv WHERE k=?" args:@[key]];
    NSData *d=[NSPropertyListSerialization dataWithPropertyList:value format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    return d && [self exec:@"INSERT OR REPLACE INTO kv(k,v) VALUES(?,?)" args:@[key,d]];
}
- (BOOL)record:(NSDictionary *)s{
    NSArray *keys=@[@"t",@"pct",@"temp",@"mv",@"ma",@"watts",@"design",@"full",@"health",@"cycles",@"state",@"thermal",@"rate",@"eta",@"source"];
    NSMutableArray *v=[NSMutableArray array];for(NSString *k in keys)[v addObject:s[k] ?: NSNull.null];
    return [self exec:@"INSERT INTO samples(t,pct,temp,mv,ma,watts,design,full,health,cycles,state,thermal,rate,eta,source) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)" args:v];
}
- (void)event:(NSString *)kind message:(NSString *)message{
    [self exec:@"INSERT INTO events(t,kind,message) VALUES(?,?,?)" args:@[@(NSDate.date.timeIntervalSince1970),kind,message]];
}
- (void)prune:(NSInteger)days now:(double)now{
    if(days<1)return;
    [self transaction:^BOOL{
        NSNumber *cut=@(now-days*86400);
        for(NSString *table in @[@"samples",@"activity",@"events"]){
            if(![self exec:[NSString stringWithFormat:@"DELETE FROM %@ WHERE t < ?",table] args:@[cut]])return NO;
        }
        return [self exec:@"DELETE FROM events WHERE rowid IN (SELECT rowid FROM events ORDER BY t DESC LIMIT -1 OFFSET 2000)" args:@[]];
    }];
}
- (NSURL *)exportJSON:(BOOL)json error:(NSError **)error{
    NSString *ext=json?@"json":@"csv";
    NSURL *file=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:
          [NSString stringWithFormat:@"BatteryGuardian-%@.%@",NSUUID.UUID.UUIDString,ext]]];
    NSArray *cols=@[@"t",@"pct",@"temp",@"mv",@"ma",@"watts",@"design",@"full",@"health",@"cycles",@"state",@"thermal",@"rate",@"eta",@"source",@"bundle",@"name",@"seconds",@"kind",@"message"];
    NSOutputStream *out=[NSOutputStream outputStreamWithURL:file append:NO];
    [out open]; sqlite3 *reader=NULL; BOOL first=YES;
    NSString *path=[BGDirectory() stringByAppendingPathComponent:@"history.sqlite"];
    BOOL ok=sqlite3_open_v2(path.fileSystemRepresentation,&reader,SQLITE_OPEN_READONLY,NULL)==SQLITE_OK;
    if(ok){sqlite3_busy_timeout(reader,1000);ok=sqlite3_exec(reader,"BEGIN",NULL,NULL,NULL)==SQLITE_OK;}
    if(ok)ok=output(out,utf(json?@"[\n":[NSString stringWithFormat:@"record,%@\r\n",[cols componentsJoinedByString:@","]]));
    for(NSString *table in @[@"samples",@"activity",@"events"]){
        if(!ok)break;
        sqlite3_stmt *s=NULL;
        NSString *q=[NSString stringWithFormat:@"SELECT * FROM %@ ORDER BY t",table];
        ok=sqlite3_prepare_v2(reader,q.UTF8String,-1,&s,NULL)==SQLITE_OK;
        int rc=SQLITE_DONE;
        while(ok && (rc=sqlite3_step(s))==SQLITE_ROW){@autoreleasepool{
            NSMutableDictionary *row=[@{@"record":table} mutableCopy];
            for(int i=0;i<sqlite3_column_count(s);i++)row[@(sqlite3_column_name(s,i))]=column(s,i) ?: NSNull.null;
            if(json){
                ok=(first || output(out,utf(@",\n"))) && output(out,[NSJSONSerialization dataWithJSONObject:row options:0 error:nil]);
            }else{
                NSMutableArray *a=[NSMutableArray arrayWithObject:table];
                for(NSString *c in cols)[a addObject:csv(row[c]==NSNull.null?nil:row[c])];
                ok=output(out,utf([[a componentsJoinedByString:@","] stringByAppendingString:@"\r\n"]));
            }
            first=NO;
        }}
        if(rc!=SQLITE_DONE)ok=NO;sqlite3_finalize(s);
    }
    if(ok && json)ok=output(out,utf(@"\n]\n"));
    sqlite3_close(reader);[out close];
    if(!ok){[NSFileManager.defaultManager removeItemAtURL:file error:nil];
        if(error)*error=[NSError errorWithDomain:BGID code:1 userInfo:@{NSLocalizedDescriptionKey:BGL(@"Export failed")}];return nil;}
    return file;
}
@end
