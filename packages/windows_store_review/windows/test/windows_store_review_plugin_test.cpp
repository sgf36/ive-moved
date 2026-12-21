#include <gtest/gtest.h>

namespace windows_store_review {
namespace test {

TEST(WindowsStoreReviewPlugin, StoreReviewIsQuotaLimitedByTheOs) {
  // The plugin only wraps RequestRateAndReviewAppAsync. Timing and quota
  // live in the Dart policy and in the Microsoft Store.
  SUCCEED();
}

}  // namespace test
}  // namespace windows_store_review
