
module ScrewM2Top(len=5, headLen = 1.5) {
	$fn=30;
    cyl(h=len, r=2.5/2) {
        align(TOP, inside=true)
            cyl(h=headLen, r=5/2);
    }
}

module ScrewM2Bottom(len=5) {
	$fn=30;
    zcyl(h=len, r=2.5/2) {
        align(TOP, inside=true)
            zcyl(h=1.7, r=3.25/2);
    }
}

module Screw25Top(len=10) { ScrewM2Top(len); };
module Screw25Bottom(len=5) { ScrewM2Bottom(len); };