static BOOL NXInstallGuestPackages(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *base = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/rootfs/var"];
    NSString *dst = [base stringByAppendingPathComponent:@"jb"];
    if (![fm createDirectoryAtPath:base withIntermediateDirectories:YES attributes:nil error:nil]) return NO;
    if (![[base stringByResolvingSymlinksInPath] hasPrefix:[[NSHomeDirectory() stringByResolvingSymlinksInPath] stringByAppendingString:@"/"]]) return NO;
    if ([fm fileExistsAtPath:dst]) return [fm fileExistsAtPath:[dst stringByAppendingPathComponent:@"usr/bin/dpkg"]];
    NSString *resources = [NXROMSlotDirectory() stringByAppendingPathComponent:@"Application/Sileo.app"];
    NSArray *index = [NSArray arrayWithContentsOfFile:[resources stringByAppendingPathComponent:@"GuestFS.plist"]];
    NSData *payload = [NSData dataWithContentsOfFile:[resources stringByAppendingPathComponent:@"GuestFS.bin"] options:NSDataReadingMappedIfSafe error:nil];
    if (!index.count || !payload.length) return NO;
    NSString *tmp = [base stringByAppendingPathComponent:[[NSUUID UUID] UUIDString]];
    if (![fm createDirectoryAtPath:tmp withIntermediateDirectories:NO attributes:nil error:nil]) return NO;
    BOOL ok = NO;
    @try {
        for (int pass=0; pass<2; ++pass) for (NSDictionary *entry in index) @autoreleasepool {
            NSString *rel = entry[@"path"], *link = entry[@"link"];
            if ((link != nil) != (pass == 1)) continue;
            if (!rel.length || rel.isAbsolutePath || [rel.pathComponents containsObject:@".."]) return NO;
            NSString *p = [tmp stringByAppendingPathComponent:rel];
            if (link) {
                NSString *resolved = [[p.stringByDeletingLastPathComponent stringByAppendingPathComponent:link] stringByStandardizingPath];
                if (link.isAbsolutePath || ![resolved hasPrefix:[tmp stringByAppendingString:@"/"]]) return NO;
                if (![fm createSymbolicLinkAtPath:p withDestinationPath:link error:nil]) return NO;
            } else if (entry[@"directory"]) {
                if (![fm createDirectoryAtPath:p withIntermediateDirectories:YES attributes:nil error:nil]) return NO;
            } else {
                NSUInteger off = [entry[@"offset"] unsignedIntegerValue], len = [entry[@"size"] unsignedIntegerValue];
                if (off > payload.length || len > payload.length-off) return NO;
                NSData *data = [payload subdataWithRange:NSMakeRange(off,len)];
                if (![fm createFileAtPath:p contents:data attributes:@{NSFilePosixPermissions:entry[@"mode"]}]) return NO;
            }
        }
        ok = [fm moveItemAtPath:tmp toPath:dst error:nil];
    } @finally {
        if (!ok) [fm removeItemAtPath:tmp error:nil];
    }
    return ok;
}
