/*
 * offset_edges.scad -- rounded offsets of RoundAnything radii points.
 *
 * Public API: offsetEdges(edges, offset)
 *   edges:  [[x, y, radius], ...], one closed polygon, either winding.
 *   offset: positive enlarges; negative shrinks; units match x/y/radius.
 *   result: [[x, y, radius], ...], ready for polyRound(result, fn).
 *
 * use <offset_edges.scad>
 * use <polyround.scad>
 * polygon(polyRound(offsetEdges(points, 2), 32));
 *
 * After normalization, matches the effective radii of polyRound's default
 * automatic limiting.
 * A true rounded offset changes convex radii by +offset and concave radii
 * by -offset. Radii stop at zero. Expanding a sharp convex corner rounds it.
 * Input radii use their absolute values, as in default polyRound.
 *
 * Domain: simple polygons whose offset preserves the remaining corner order.
 * Local arc/line and arc/arc joins are trimmed when a radius reaches zero.
 * This is not a polygon-boolean/general contour-reconstruction algorithm.
 * Assertions catch collapsed/reversed edges, control-polygon crossings and
 * neighboring fillet overlap. They do NOT detect all nonlocal collisions
 * between rounded arcs and distant features. Such collisions are outside
 * the supported domain, even when the final offset would be a single loop.
 *
 * An optional duplicate closing point must repeat the first radius. Straight
 * collinear points are removed before limiting radii; their own radius is
 * ignored. Other duplicate points and U-turns are errors.
 * Zero offset returns this normalized representation, not necessarily the
 * original array. No RoundAnything dependency is needed to call this function.
 *
 * Tested with OpenSCAD 2021.01.
 */

function offsetEdges(edges, offset) =
    assert(is_list(edges), "offsetEdges: edges must be an array.")
    assert(len(edges) >= 3, "offsetEdges: at least three vertices are required.")
    assert(_oe_finite(offset), "offsetEdges: offset must be a finite number.")
    assert(_oe_valid_rows(edges),
           "offsetEdges: every vertex must be exactly three finite numbers [x,y,radius].")
    let(
        // A local origin avoids cancellation in area calculations far from (0,0).
        origin = [edges[0][0], edges[0][1]],
        local = [for (e = edges) [e[0]-origin[0], e[1]-origin[1], abs(e[2])]],
        scale = _oe_extent(local),
        eps = scale * 1e-9
    )
    assert(scale > 0 && _oe_finite(scale),
           "offsetEdges: polygon must have nonzero finite extent.")
    let(
        input = _oe_open_loop(local, eps),
        p = [for (e = input) _oe_xy(e)],
        n = len(p)
    )
    assert(n >= 3, "offsetEdges: at least three distinct vertices are required.")
    assert(_oe_nonzero_edges(p, eps),
           "offsetEdges: consecutive duplicate vertices or zero-length edges.")
    let(
        area2 = _oe_area2(p),
        winding = sign(area2),
        directions = _oe_directions(p)
    )
    assert(abs(area2) > scale*eps,
           "offsetEdges: polygon has zero or numerically negligible signed area.")
    assert(_oe_simple(p, eps),
           "offsetEdges: input control polygon crosses or touches itself.")
    let(
        frames = _oe_frames(directions, winding),
        // A point in the middle of a straight edge is not a fillet corner.
        corners = [for (i = [0:n-1]) if (frames[i][1] != 0)
                   [p[i][0], p[i][1], input[i][2]]]
    )
    assert(len(corners) >= 3,
           "offsetEdges: fewer than three noncollinear corners remain.")
    let(
        cp = [for (e = corners) _oe_xy(e)],
        cu = _oe_directions(cp),
        cf = _oe_frames(cu, winding),
        radii = [for (e = corners) e[2]],
        tangents = [for (i = [0:len(corners)-1]) radii[i]*cf[i][2]],
        effective = _oe_limit_radii(cp, radii, tangents),
        result = [for (i = [0:len(corners)-1])
            let(q = cp[i] + offset*cf[i][0])
            [q[0], q[1], max(0, effective[i] + offset*cf[i][1])]],
        qp = [for (e = result) _oe_xy(e)]
    )
    assert(_oe_valid_rows(result), "offsetEdges: numeric overflow in offset.")
    assert(_oe_forward_edges(qp, cu, eps),
           "offsetEdges: offset collapses or reverses an edge; contour reconstruction is required.")
    assert(winding*_oe_area2(qp) > scale*eps,
           "offsetEdges: offset collapses or inverts the polygon.")
    assert(_oe_simple(qp, eps),
           "offsetEdges: offset control polygon crosses or touches itself; contour reconstruction is required.")
    let(
        trimmed = _oe_fillets_fit(result, cf, eps) ? result :
                  _oe_trim_local(result, cf, cu, winding, eps),
        tp = [for (e = trimmed) _oe_xy(e)]
    )
    assert(_oe_valid_rows(trimmed) && _oe_nonzero_edges(tp, eps),
           "offsetEdges: local trimming consumed a corner; contour reconstruction is required.")
    assert(winding*_oe_area2(tp) > scale*eps && _oe_simple(tp, eps),
           "offsetEdges: locally trimmed polygon crosses or collapses; contour reconstruction is required.")
    assert(_oe_sharp_edges_forward(trimmed,cu,eps),
           "offsetEdges: local trimming consumes a straight segment; contour reconstruction is required.")
    let(tf = _oe_frames(_oe_directions(tp), winding))
    assert(_oe_preserves_circles(result,cf,trimmed,tf,eps),
           "offsetEdges: local trimming changes a surviving arc; contour reconstruction is required.")
    assert(_oe_fillets_fit(trimmed, tf, eps),
           "offsetEdges: fillets still overlap after local trimming; contour reconstruction is required.")
    [for (e = trimmed) [e[0]+origin[0], e[1]+origin[1], e[2]]];


// Private helpers. The prefix avoids collisions when imported with use/include.

function _oe_finite(x) = is_num(x) ? (x-x == 0) : false;

function _oe_valid_rows(rows) =
    len([for (e = rows)
        if (!(is_list(e) ?
              (len(e) == 3 ? _oe_finite(e[0]) && _oe_finite(e[1]) && _oe_finite(e[2]) : false)
              : false)) 1]) == 0;

function _oe_xy(p) = [p[0], p[1]];
function _oe_cross(a, b) = a[0]*b[1] - a[1]*b[0];
function _oe_prev(i, n) = (i+n-1)%n;
function _oe_next(i, n) = (i+1)%n;
function _oe_sum(a, i=0, total=0) =
    i == len(a) ? total : _oe_sum(a, i+1, total+a[i]);

function _oe_extent(p) =
    norm([max([for (v = p) v[0]])-min([for (v = p) v[0]]),
          max([for (v = p) v[1]])-min([for (v = p) v[1]])]);

function _oe_open_loop(p, eps) =
    norm(_oe_xy(p[0])-_oe_xy(p[len(p)-1])) > eps ? p :
    assert(abs(p[0][2]-p[len(p)-1][2]) <= eps,
           "offsetEdges: duplicate closing vertex must repeat the first radius.")
    [for (i = [0:len(p)-2]) p[i]];

function _oe_nonzero_edges(p, eps) =
    min([for (i = [0:len(p)-1]) norm(p[_oe_next(i,len(p))]-p[i])]) > eps;

function _oe_area2(p) =
    _oe_sum([for (i = [0:len(p)-1])
             _oe_cross(p[i]-p[0], p[_oe_next(i,len(p))]-p[0])]);

function _oe_directions(p) =
    [for (i = [0:len(p)-1])
        let(v = p[_oe_next(i,len(p))]-p[i]) v/norm(v)];

// Each frame is [unit-offset miter displacement, convexity sign, tan(|turn|/2)].
// Using |u+v|^2/2 instead of 1+u.v avoids cancellation near a U-turn.
function _oe_frames(u, winding) =
    [for (i = [0:len(u)-1])
        let(a = u[_oe_prev(i,len(u))], b = u[i],
            s = a+b, denominator = (s*s)/2,
            cross = _oe_cross(a,b))
        assert(denominator > 1e-20,
               "offsetEdges: a U-turn or nearly reversed edge has no stable offset intersection.")
        let(straight = abs(cross) <= 1e-12 && a*b > 0,
            turn = straight ? 0 : winding*sign(cross))
        [winding*[s[1],-s[0]]/denominator,
         turn, straight ? 0 : abs(cross)/denominator]];

// Algebraically equivalent to default polyRound/round5points radius limiting.
function _oe_edge_factor(length, tangent_sum) =
    tangent_sum == 0 ? 1 : min(1, length/tangent_sum);

function _oe_limit_radii(p, r, t) =
    [for (i = [0:len(p)-1])
        let(prev = _oe_prev(i,len(p)), next = _oe_next(i,len(p)))
        r[i]*min(_oe_edge_factor(norm(p[i]-p[prev]), t[prev]+t[i]),
                 _oe_edge_factor(norm(p[next]-p[i]), t[i]+t[next]))];

function _oe_forward_edges(q, source_directions, eps) =
    min([for (i = [0:len(q)-1])
        (q[_oe_next(i,len(q))]-q[i])*source_directions[i]]) > eps;

function _oe_fillets_fit(p, frames, eps) =
    len([for (i = [0:len(p)-1])
        let(j = _oe_next(i,len(p)))
        if (p[i][2]*frames[i][2] + p[j][2]*frames[j][2]
            > norm(_oe_xy(p[j])-_oe_xy(p[i])) + eps) 1]) == 0;

// When a radius reaches zero, an adjacent circle can extend past its old
// tangent line's intersection. Keep the circles, trim their sweeps, and move
// the sharp joint to the surviving line/circle or circle/circle intersection.
// Arc records: [center, radius, start point, end point, direction (+1 CCW)].
function _oe_arc(p, f, u, winding, i) =
    let(q = _oe_xy(p[i]), r = p[i][2], n = len(p))
    [q - f[i][1]*r*f[i][0], r,
     q - r*f[i][2]*u[_oe_prev(i,n)],
     q + r*f[i][2]*u[i], winding*f[i][1]];

function _oe_gap(p, f, i) =
    let(j = _oe_next(i,len(p)))
    norm(_oe_xy(p[j])-_oe_xy(p[i])) - p[i][2]*f[i][2] - p[j][2]*f[j][2];

function _oe_trim_local(p, f, u, winding, eps) =
    let(
        n = len(p),
        arcs = [for (i = [0:n-1]) _oe_arc(p,f,u,winding,i)],
        gaps = [for (i = [0:n-1]) _oe_gap(p,f,i)],
        joints = [for (i = [0:n-1])
            p[i][2] == 0 && (gaps[_oe_prev(i,n)] < -eps || gaps[i] < -eps)
            ? _oe_trim_joint(p,arcs,gaps,u,i,eps) : _oe_xy(p[i])]
    )
    [for (i = [0:n-1])
        let(prev = _oe_prev(i,n), next = _oe_next(i,n),
            trim_start = p[prev][2] == 0 && gaps[prev] < -eps,
            trim_end = p[next][2] == 0 && gaps[i] < -eps,
            q = p[i][2] == 0 ? joints[i] :
                trim_start || trim_end ?
                _oe_arc_control(arcs[i],
                    trim_start ? joints[prev] : arcs[i][2],
                    trim_end ? joints[next] : arcs[i][3], eps) : _oe_xy(p[i]))
        [q[0],q[1],p[i][2]]];

function _oe_trim_joint(p, arcs, gaps, u, i, eps) =
    let(
        n = len(p), prev = _oe_prev(i,n), next = _oe_next(i,n),
        before = gaps[prev] < -eps, after = gaps[i] < -eps,
        q = _oe_xy(p[i]),
        candidates = before && after ? _oe_circle_circle(arcs[prev],arcs[next],eps) :
                     before ? _oe_circle_line(arcs[prev],q,u[i],eps) :
                              _oe_circle_line(arcs[next],q,u[prev],eps),
        valid = [for (v = candidates) if (
            (before ? _oe_on_arc(arcs[prev],v,eps) :
                      (v-arcs[prev][3])*u[prev] >= -eps) &&
            (after ? _oe_on_arc(arcs[next],v,eps) :
                     (arcs[next][2]-v)*u[i] >= -eps)) v]
    )
    assert(len(valid) > 0,
           "offsetEdges: a vanished fillet consumes another feature; contour reconstruction is required.")
    // Follow the local branch continuously from the original line intersection.
    len(valid) == 1 ? valid[0] :
    norm(valid[0]-q) <= norm(valid[1]-q) ? valid[0] : valid[1];

function _oe_circle_line(arc, p, u, eps) =
    let(c = arc[0], r = arc[1], foot = p - ((p-c)*u)*u,
        distance = norm(foot-c), h2 = (r-distance)*(r+distance))
    h2 < -eps*(2*r+eps) ? [] :
    let(h = sqrt(max(0,h2))) [foot-h*u,foot+h*u];

function _oe_circle_circle(a, b, eps) =
    let(v = b[0]-a[0], d = norm(v), ra = a[1], rb = b[1])
    d <= eps || d > ra+rb+eps || d < abs(ra-rb)-eps ? [] :
    let(u = v/d, x = (d*d+(ra-rb)*(ra+rb))/(2*d),
        h2 = (ra-x)*(ra+x))
    h2 < -eps*(2*ra+eps) ? [] :
    let(mid = a[0]+x*u, side = sqrt(max(0,h2))*[-u[1],u[0]])
    [mid+side,mid-side];

function _oe_arc_parameter(arc, p) =
    let(a = arc[2]-arc[0], b = p-arc[0])
    arc[4]*atan2(_oe_cross(a,b),a*b);

function _oe_on_arc(arc, p, eps) =
    arc[1] <= 0 ? false :
    let(t = _oe_arc_parameter(arc,p),
        end = _oe_arc_parameter(arc,arc[3]),
        angle_eps = 57.29577951308232*eps/arc[1])
    abs(norm(p-arc[0])-arc[1]) <= 4*eps &&
    t >= -angle_eps && t <= end+angle_eps;

function _oe_arc_control(arc, start, end, eps) =
    assert(_oe_on_arc(arc,start,eps) && _oe_on_arc(arc,end,eps) &&
           _oe_arc_parameter(arc,end) > _oe_arc_parameter(arc,start) &&
           norm(end-start) > eps,
           "offsetEdges: local trimming consumes an arc; contour reconstruction is required.")
    let(a = (start-arc[0])/norm(start-arc[0]),
        b = (end-arc[0])/norm(end-arc[0]), s = a+b, denominator = (s*s)/2)
    assert(denominator > 1e-20,
           "offsetEdges: trimmed arc has no stable tangent intersection.")
    arc[0]+arc[1]*s/denominator;

function _oe_preserves_circles(before, bf, after, af, eps) =
    len([for (i = [0:len(before)-1]) if (before[i][2] > 0)
        let(r = before[i][2],
            old_center = _oe_xy(before[i])-bf[i][1]*r*bf[i][0],
            new_center = _oe_xy(after[i])-af[i][1]*r*af[i][0])
        if (bf[i][1] != af[i][1] || norm(old_center-new_center) > 8*eps) 1]) == 0;

function _oe_sharp_edges_forward(p, u, eps) =
    len([for (i = [0:len(p)-1]) let(j = _oe_next(i,len(p)))
        if (p[i][2] == 0 && p[j][2] == 0)
        if ((_oe_xy(p[j])-_oe_xy(p[i]))*u[i] <= eps) 1]) == 0;

// Intersection checks include touching/overlapping nonadjacent segments.
function _oe_side(a, b, p, eps) =
    let(v = b-a, c = _oe_cross(v,p-a), tolerance = eps*norm(v))
    c > tolerance ? 1 : c < -tolerance ? -1 : 0;

function _oe_in_box(p, a, b, eps) =
    p[0] >= min(a[0],b[0])-eps && p[0] <= max(a[0],b[0])+eps &&
    p[1] >= min(a[1],b[1])-eps && p[1] <= max(a[1],b[1])+eps;

function _oe_intersects(a, b, c, d, eps) =
    let(ab_c = _oe_side(a,b,c,eps), ab_d = _oe_side(a,b,d,eps),
        cd_a = _oe_side(c,d,a,eps), cd_b = _oe_side(c,d,b,eps))
    (ab_c*ab_d < 0 && cd_a*cd_b < 0) ||
    (ab_c == 0 && _oe_in_box(c,a,b,eps)) ||
    (ab_d == 0 && _oe_in_box(d,a,b,eps)) ||
    (cd_a == 0 && _oe_in_box(a,c,d,eps)) ||
    (cd_b == 0 && _oe_in_box(b,c,d,eps));

function _oe_simple(p, eps) =
    let(n = len(p))
    len([for (i = [0:n-1], j = [0:n-1])
        if (j > i+1 && !(i == 0 && j == n-1))
        if (_oe_intersects(p[i], p[_oe_next(i,n)],
                           p[j], p[_oe_next(j,n)], eps)) 1]) == 0;
