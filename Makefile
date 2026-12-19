little-phase-backyard: main.odin
	odin build -out=$@ -file $<

run: little-phase-backyard
	./$<

clean:
	rm -f little-phase-backyard

 .PHONY: run clean

