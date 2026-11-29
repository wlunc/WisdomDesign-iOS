#!/usr/bin/env bash
# Release gate: every git tag must have a CHANGELOG section dated with the tag's date and a
# compatibility statement; every non-baseline minor must have an UPGRADING section.
#
#   Scripts/check-changelog.sh
#
# Exit 0 = release notes are consistent with tags + UPGRADING.md. See CHANGELOG.md checklist #6.
set -u
cd "$(dirname "$0")/.."

CHANGELOG=CHANGELOG.md
UPGRADING=UPGRADING.md
fail=0

[ -f "$CHANGELOG" ] || { echo "FAIL: missing $CHANGELOG"; exit 1; }
[ -f "$UPGRADING" ] || { echo "FAIL: missing $UPGRADING"; exit 1; }
grep -q '^## \[Unreleased\]' "$CHANGELOG" || { echo "FAIL: missing '## [Unreleased]'"; fail=1; }

tags=$(git tag --sort=version:refname)
if [ -z "$tags" ]; then
  echo "changelog OK: no tags yet (only [Unreleased] checked)"
  exit "$fail"
fi

for tag in $tags; do
  version=${tag#v}
  date=$(git log -1 --format=%ad --date=short "$tag")
  heading="## [$version] - $date"
  if ! grep -qF "$heading" "$CHANGELOG"; then
    echo "FAIL: CHANGELOG missing section for tag $tag (expected '$heading')"
    fail=1
    continue
  fi

  body=$(awk -v h="$heading" 'index($0,h)==1{f=1;next} /^## \[/{f=0} f' "$CHANGELOG")
  if ! grep -q '^### Breaking' <<<"$body" && ! grep -q '无源级 breaking' <<<"$body"; then
    echo "FAIL: $version has no '### Breaking' section and no '无源级 breaking' statement"
    fail=1
  fi

  # 0.0.x is the baseline release; later minors must document an upgrade path.
  case "$version" in
    0.0.*) ;;
    *)
      minor=$(cut -d. -f1,2 <<<"$version")
      if ! grep -q "^## ${minor}\.x" "$UPGRADING"; then
        echo "FAIL: $UPGRADING missing section for ${minor}.x (tag $tag)"
        fail=1
      fi ;;
  esac
done

if [ "$fail" -ne 0 ]; then
  echo "release notes INCONSISTENT"
  exit 1
fi
echo "changelog OK: $(wc -w <<<"$tags" | tr -d ' ') tagged versions have sections + compatibility statements; UPGRADING covers each minor"
