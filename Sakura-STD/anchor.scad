$_matrix = IDENT;
$_anchor_matrix = IDENT;

module translate(v) {
    $_matrix = $_matrix * translate(v);
    _translate(v) children();
}

module rotate(a,v) {
    $_matrix = $_matrix * rot(a=a,v=v);
    _rotate(a,v) children();
}

module scale(v) {
    $_matrix = $_matrix * scale(v);
    _scale(v) children();
}

module multmatrix(m) {
    $_matrix = $_matrix * m;
    _multmatrix(m) children();
}

module save_transform() {
    $_matrix = IDENT;
    children();
}

module reset_transform() {
    _multmatrix(matrix_inverse($_matrix)) save_transform() children();
}


module anchor_translate(v) {
    $_matrix = $_matrix * translate(v);
    $_anchor_matrix = $_anchor_matrix * translate(v);
    _translate(v) children();
}

$show_anchor = true;

$assert_anchor_matrix = true;

_anchors = [];

module make_anchor(name) {
    assert(name != undef, "name must be provided!");
    current = struct_val(_anchors, name);
    isEquals = approx(current, $_matrix);
    if (current == undef || !isEquals) {
        echo(str("Append or replace this matrix in the front of your design:\n\n_anchors = struct_set([], [\n    \"", name ,"\", ", $_matrix, ",\n]);\n\n"));
    }
    if ($assert_anchor_matrix) {
        assert(current != undef, "anchor not exists!");
        assert(isEquals, "anchor matrix not match!");
    }
    if ($show_anchor) {
        %only_preview() {
            color("purple") sphere(0.25, $fn=30);
            zmove(0.5)
            color("purple") text3d(str("@", name), h=0.1, size=0.75, anchor=CENTER, orient=FRONT);
        }
    }
    children();
}

module preview_anchor(name) {
    assert(name != undef, "name must be provided!");
    offset = struct_val(_anchors, name);
    assert(offset != undef, "anchor not exists!");
    reset_transform()
        _multmatrix($_anchor_matrix * offset)
			%only_preview() {
				color("purple") sphere(0.25, $fn=30);
				zmove(0.5)
				color("purple") text3d(str("@", name), h=0.1, size=0.75, anchor=CENTER, orient=FRONT);
			}
}

module at_anchor(name) {
    assert(name != undef, "name must be provided!");
    offset = struct_val(_anchors, name);
    assert(offset != undef, "anchor not exists!");
    reset_transform()
        _multmatrix($_anchor_matrix * offset)
            children();
}