#include "Walker.h"
#include <sys/stat.h>
#include <fts.h>
#include <errno.h>
#include <string.h>
#include <stdlib.h>

int walkLocal(const char *path, Visit visit) {
    char *roots[] = { (char *)path, NULL };
    FTS *tree = fts_open(roots, FTS_PHYSICAL|FTS_XDEV|FTS_NOCHDIR, NULL);
    if (!tree) { visit(4, path, 0, errno, 0, 0, 0); return 0; }
    int64_t tick=0, count=0, total=0;
    int stopped=0;
    FTSENT *e;
    dev_t rootDev=0;
    for (;;) {
        errno=0;
        e=fts_read(tree);
        if (!e) { if (errno) visit(4,path,0,errno,0,0,0); break; }
        if ((tick++ & 511)==0 && visit(0,e->fts_path,total,0,count,0,0)<0) { stopped=1; break; }
        struct stat *s=e->fts_statp;
        switch(e->fts_info) {
        case FTS_D: {
            e->fts_number=0;
            if (!e->fts_level) rootDev=s->st_dev;
            int skip=0;
            if (s->st_dev!=rootDev) skip=-3;
            else if (s->st_flags & SF_DATALESS) skip=-2;
            else if (e->fts_level>0 && (e->fts_level<5 || strstr(e->fts_name,".photoslibrary") ||
                     !strcmp(e->fts_name,"CloudStorage") || !strcmp(e->fts_name,"Mobile Documents") ||
                     !strcmp(e->fts_name,".Trash") || !strcmp(e->fts_name,".Trashes"))) {
                if (visit(5,e->fts_path,0,0,count,0,0)) skip=-1;
            }
            if (skip) {
                visit(4,e->fts_path,0,skip,count,0,0);
                e->fts_number=-1;
                fts_set(tree,e,FTS_SKIP);
            }
            break;
        }
        case FTS_DP:
            if (e->fts_number<0) break;
            if (e->fts_level>0) e->fts_parent->fts_number+=e->fts_number;
            if (e->fts_number>=1000000 || e->fts_level<=1)
                visit(1,e->fts_path,e->fts_number,s->st_mtimespec.tv_sec,count,s->st_ino,s->st_dev);
            break;
        case FTS_F: {
            if (s->st_flags & SF_DATALESS) { visit(4,e->fts_path,0,-2,count,0,0); break; }
            if (s->st_nlink>1 && visit(3,e->fts_path,0,0,count,s->st_ino,s->st_dev)) break;
            int64_t bytes=s->st_blocks * 512LL;
            if (e->fts_level>0) e->fts_parent->fts_number+=bytes;
            total+=bytes;
            ++count;
            if (bytes>=50000000) visit(2,e->fts_path,bytes,s->st_mtimespec.tv_sec,count,s->st_ino,s->st_dev);
            break;
        }
        case FTS_SL: case FTS_SLNONE:
            if (!e->fts_level) visit(4,e->fts_path,0,-4,count,0,0);
            break;
        case FTS_NS: case FTS_ERR: case FTS_DNR: case FTS_DC:
            visit(4,e->fts_path,0,e->fts_errno,count,0,0); break;
        default: break;
        }
    }
    if (!stopped && visit(0,path,total,0,count,0,0)<0) stopped=1;
    fts_close(tree);
    return stopped;
}

#include <unistd.h>
#include <limits.h>
// Refuse redirected roots, nested mounts, foreign files, links and partial enumeration.
int lensInventory(const char *path, CacheVisitor block) {
    char resolved[PATH_MAX];
    if (!realpath(path,resolved) || strcmp(resolved,path)!=0) return 0;
    char *args[]={(char *)path,NULL};
    FTS *tree=fts_open(args, FTS_PHYSICAL|FTS_NOCHDIR|FTS_XDEV, NULL);
    if (!tree) return 0;
    dev_t dev=0;
    int good=1;
    uid_t uid=getuid();
    while (good) {
        errno=0;
        FTSENT *e=fts_read(tree);
        if (!e) { if (errno) good=0; break; }
        if (e->fts_info==FTS_DP) continue;
        if (e->fts_info!=FTS_D && e->fts_info!=FTS_F) { good=0; break; }
        struct stat *s=e->fts_statp;
        int dir=e->fts_info==FTS_D;
        if (e->fts_level==0) { if (!dir) { good=0; break; } dev=s->st_dev; }
        if (s->st_dev!=dev || (!dir && s->st_nlink!=1) || s->st_uid!=uid ||
           (s->st_flags&(SF_DATALESS|UF_IMMUTABLE|SF_IMMUTABLE))) {good=0;break;}
        good=block(e->fts_path,s->st_ino,s->st_size,s->st_ctimespec.tv_sec,
            s->st_ctimespec.tv_nsec,dir,dir ? 0:s->st_blocks*512LL);
    }
    fts_close(tree);
    return good;
}
