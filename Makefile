# Makefile - build the slide deck and the labs.
#
#   make            slides (PDF)
#   make slides     slides/ebpf-linux-slides.pdf
#   make labs       compile the labs (labs/Makefile; no root needed)
#   make lint       shellcheck the scripts, byte-compile the Python labs
#   make clean      remove build intermediates (keeps the PDF)

SLIDES_MD  := slides/ebpf-linux-slides.md
SLIDES_PDF := slides/ebpf-linux-slides.pdf

.PHONY: all slides labs lint clean

all: slides

slides: $(SLIDES_PDF)

$(SLIDES_PDF): $(SLIDES_MD) slides/theme.css slides/build-slides.sh $(wildcard slides/diagrams/*.dot slides/images/*)
	slides/build-slides.sh $(SLIDES_MD) $@

labs:
	$(MAKE) -C labs

lint:
	shellcheck slides/build-slides.sh
	$(MAKE) -C labs lint

clean:
	rm -rf slides/build
	$(MAKE) -C labs clean
