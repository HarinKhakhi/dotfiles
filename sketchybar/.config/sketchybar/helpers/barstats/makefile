bin/barstats: barstats.m sketchybar.h | bin
	clang -std=c11 -O2 -fobjc-arc -framework AppKit -framework IOKit $< -o $@

bin:
	mkdir -p bin
