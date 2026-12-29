.PHONY: test
test:
	mkdir -p build
	iverilog -g2012 -s DemoTB -o build/demo rtl/*.v sim/DemoTB.sv
	cd build && vvp demo
