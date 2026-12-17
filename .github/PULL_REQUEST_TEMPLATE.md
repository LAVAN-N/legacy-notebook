## Summary

<!-- Describe what this PR changes and why. -->

## Related Specs / Issues

<!-- Link spec files (e.g. specs/inventory-spec.md) or issue numbers if applicable. -->

## Checklist

- [ ] `cd app && dart run build_runner build --delete-conflicting-outputs` run (no uncommitted generated diffs)
- [ ] `cd app && flutter analyze` passes with 0 errors
- [ ] `cd app && flutter test` passes
- [ ] No raw `Colors.*` or hex literals added in `lib/features/`
- [ ] Business rules in `AGENTS.md` §2 verified (`CARRY_FORWARD` does not reduce outstanding, `Advance <= Sale Total`, `₹` `en_IN` formatting)
- [ ] No secrets, `.jks`, `key.properties`, or `dart_defines.json` included in diff
- [ ] If Supabase schema changed: additive SQL migration is ready to deploy **before** app release
