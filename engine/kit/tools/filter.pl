# filter.pl : what tools/clang-21 does to the intermediate code before clang sees it (perl -i -n)
# 1. No question at every read and write whether the address is 0: a missing object reads as zeros, as the scripts know it from Rive.
# 2. Reading and writing of memory (mem.blood: get_, put_, peek_, poke_) as one instruction each. The distance of a field is part of the instruction.
# 3. The long functions that run once at the start stay as they are: some passes of the compiler take the square of their length.
our ($skip, %T);
BEGIN { %T = (f64 => ['double', 8], f32 => ['float', 4], i64 => ['i64', 8], u64 => ['i64', 8], i32 => ['i32', 4], u32 => ['i32', 4], i16 => ['i16', 2], u16 => ['i16', 2], i8 => ['i8', 1], u8 => ['i8', 1]); }
if ($skip) { $skip = 0 if /^\}/; next }
if (/^define /) {
  if (/\@blood\$game_game\.(get|put|peek|poke)_(f64|f32|i64|u64|i32|u32|i16|u16|i8|u8)\$\w+\((.*?)\)[^()]*\{\s*$/) {
    my ($what, $k, $args) = ($1, $2, $3); my ($t, $a) = @{$T{$k}}; my ($p) = $args =~ /^(i32|i64)/; my ($r) = /fastcc (?:noundef |signext |zeroext )*(\S+) \@blood/;
    print; my $far = $what =~ /^p(ee|o)k/; print "  %q = inttoptr $p %arg_0 to ptr\n"; print "  %w = getelementptr inbounds nuw i8, ptr %q, i32 %arg_1\n" if $far; my $at = $far ? '%w' : '%q'; my $v = $far ? '%arg_2' : '%arg_1';
    if ($what =~ /^(get|peek)$/) { print "  %v = load $t, ptr $at, align $a\n  ret $t %v\n}\n" } else { print "  store $t $v, ptr $at, align $a\n  ret $r 0\n}\n" }
    $skip = 1; next;
  }
  if (/\@blood\$game_game\.(\w+_init|start__\d+|atlas_read|atlas_attach)\$/ && !/available_externally|alwaysinline/) { s/ inlinehint//g; s/ noinline//g; s/ align 64//; s/ (#\d+) \{\s*$/ noinline optnone $1 {\n/ }
}
elsif (/^\s*%\S+ = call fastcc i8 \@blood\$std\.ffi\.ffi_ptr_nonnull\$/) { s/^(\s*)(%\S+ = )call .*$/$1$2add i8 0, 0/ }
print;
