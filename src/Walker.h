#pragma once
#include <stdint.h>
// Event: 0 heartbeat, 1 directory, 2 large file, 3 hardlink, 4 skipped, 5 policy.
// A negative reply cancels. For 3 and 5, reply 1 skips the item.
typedef int (^Visit)(int, const char *, int64_t, int64_t, int64_t, uint64_t, int32_t);
int walkLocal(const char *path, Visit visit);

typedef int (^CacheVisitor)(const char *, uint64_t, int64_t, int64_t, int64_t, int, int64_t);
int lensInventory(const char *path, CacheVisitor block);
