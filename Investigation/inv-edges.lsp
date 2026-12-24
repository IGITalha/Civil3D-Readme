;;; EDGES - investigation only (does not change the polyline)
;;; Pick a closed polyline (the Prop-AR outline). It:
;;;   1. finds each edge's partner across the road and the width (yellow lines)
;;;      (width measured in the middle of where the two edges sit side by side; near a whole 5 m but
;;;       more than 0.1 m off -> CHECK note: B35)
;;;      (an arc edge is followed in short straight pieces of 0.4 deg or less: B29)
;;;   2. gives every edge a label (number colour in the drawing):
;;;        side       (magenta) has a partner across the road
;;;        cut corner (cyan)    at a bend: one edge on its own where the road turns, cutting across
;;;                             the turn (any size: 10 x 10 or 10 x 15), same width on both sides
;;;                             at an end: the side carried straight on lands on a corner of the end;
;;;                             the edges outside that line are the cut corner
;;;                             where the road narrows without turning: a short slant (fixed width
;;;                             before and after, no longer along the road than the narrower road is
;;;                             wide) is a cut corner too, e.g. 5 x 2.5 (B37); size not whole 2.5 m = CHECK
;;;        end        (green)   a run of edges with no partner where the road turns round
;;;                             (the edge before the run and the edge after it are partners)
;;;        step       (blue)    a run square across the road (80 deg or more) between two widths:
;;;                             the width jumps with no length along the road, so no piece of its own
;;;        variable   (white)   any other run of edges with no partner (the width is changing)
;;;   3. draws split lines and the width pieces (layer "AI Test Pieces"):
;;;        width change in the middle  -> square across at both ends of the run (snaps to a corner
;;;                                       within 0.5 m; if it lands within half the width of a corner
;;;                                       where the other side changes width or starts narrowing,
;;;                                       corner to corner: B23)
;;;        width change at a bend      -> corner to corner, if the widths right at the corner differ
;;;                                       (a long edge can be across from both a 20 and a 30: B32);
;;;                                       one line per corner, so no sliver is left (B36)
;;;        width change at a cut corner -> outer corner to the end of the cut on the wider side:
;;;                                       the cut corner goes with the narrower road (B26)
;;;        short slant (B37)           -> wide end of the cut to straight across from its narrow end;
;;;                                       both sides narrowing at one place: one line straight across
;;;                                       between the two wide ends (both go with the narrower road)
;;;        end with an edge under 25 deg to the road that runs along it farther than the road is wide
;;;                                    -> the road narrows there; that bit is Variable. Cut: corner to
;;;                                       corner (B23) unless a corner is the pointed tip of the road
;;;                                       (turns back over 135 deg), else the end edge carried across,
;;;                                       else square across from the last full-width corner
;;;        end edges all cutting across (25 deg or more) -> just the end, no split
;;;        T-junction: an edge between the two sides of a road arm -> road end, even with a far
;;;                                       parallel edge, if that edge has a nearer partner (B28)
;;;        short road (one rectangle, every edge has a partner, one edge lies along the pad Prop-WS)
;;;                                    -> that edge and the one across are the ends: width = end's
;;;                                       length, length = gap between the ends, no split (B27)
;;;        single end edge that is a funnel closing to a point -> square across, funnel Variable (B34)
;;;        each piece: sides running together at one width -> that width, otherwise Variable
;;;                                       (widths within 0.1 m are the same; named after the whole metre: B33)
;;;   4. generates the centreline (layer "AI Test Centreline", cut per piece, piece colour, length on it):
;;;      through the middle of every line across
;;;      the road (split lines, bends, and at a cut corner the lines from the outer corner to both
;;;      ends of the cut), straight middle to middle, out to the outline at both ends
;;;      (where that straight line would leave the road, it follows the middle of the road: B30)
;;;      (a stepped end - two parallel end edges with a jog between - goes on to the far one: B31)
;;;      (a wide end that bends away, where the straight line would leave through a side of the end:
;;;       halfway between the two sides of the end to the middle of the end edge, the one running
;;;       across the road within 15 deg of the line across the end: B38, 26105)
;;;   5. lists everything, with the pieces added up like the Area Required table (Length = the
;;;      generated centreline cut at the split lines) and a self-check
;;;   6. labels every cut corner outside the outline, along the cut, as drafters do: "15x15 Cut Corner"
;;;      (layer "AI Test Labels"; a cut corner drawn as two lines gets one label; bigger number first: B39)
;;; Test layers ("AI Test ...") do not plot. One UNDO removes it all.
;;; Report saved to Documents\AreaInfo\<drawing> - EDGES.txt and opened in Notepad.

(vl-load-com)

;; ---------- small maths ----------
(defun ed:ang (p q) (* 180.0 (/ (angle p q) pi)))             ; direction in degrees (used only for differences)
(defun ed:adiff (a b / d)                                      ; smallest difference between two directions, 0..180
  (setq d (rem (abs (- a b)) 360.0))
  (if (> d 180.0) (- 360.0 d) d))
(defun ed:sdiff (a b) (- (rem (+ (- b a) 540.0) 360.0) 180.0))  ; turn from direction a to b, -180..180
(defun ed:sub (a b) (list (- (car a) (car b)) (- (cadr a) (cadr b))))
(defun ed:dot (a b) (+ (* (car a) (car b)) (* (cadr a) (cadr b))))
(defun ed:crs (a b) (- (* (car a) (cadr b)) (* (cadr a) (car b))))
(defun ed:pad (s n) (while (< (strlen s) n) (setq s (strcat s " "))) s)
(defun ed:take (l k / o) (repeat k (setq o (cons (car l) o) l (cdr l))) (reverse o))   ; first k items
(defun ed:drop (l k) (repeat k (setq l (cdr l))) l)                                  ; all but the first k
(defun ed:setn (l k v / i) (setq i -1) (mapcar '(lambda (x) (setq i (1+ i)) (if (= i k) v x)) l))
(defun ed:range (m / i o) (setq i m) (while (> i 0) (setq i (1- i) o (cons i o))) o)  ; 0 .. m-1

(defun ed:area (pl / a i p q)                                  ; area of a closed list of points (shoelace)
  (setq a 0.0 i 0)
  (while (< i (length pl))
    (setq p (nth i pl) q (nth (rem (1+ i) (length pl)) pl)
          a (+ a (- (* (car p) (cadr q)) (* (car q) (cadr p)))) i (1+ i)))
  (abs (/ a 2.0)))

(defun ed:centre (pl / a cx cy i p q f)                        ; middle of a closed list of points
  (setq a 0.0 cx 0.0 cy 0.0 i 0)
  (while (< i (length pl))
    (setq p (nth i pl) q (nth (rem (1+ i) (length pl)) pl)
          f (- (* (car p) (cadr q)) (* (car q) (cadr p)))
          a (+ a f) cx (+ cx (* (+ (car p) (car q)) f)) cy (+ cy (* (+ (cadr p) (cadr q)) f)) i (1+ i)))
  (if (> (abs a) 1e-9) (list (/ cx (* 3.0 a)) (/ cy (* 3.0 a))) (car pl)))

;; ---------- drawing ----------
(defun ed:layer (nm col)
  (if (not (tblsearch "LAYER" nm))
    (entmake (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord")
                   (cons 2 nm) '(70 . 0) (cons 62 col) '(6 . "Continuous") '(290 . 0)))))

(defun ed:text (p s h col lay)
  (entmake (list '(0 . "TEXT") (cons 8 lay) (cons 10 p) (cons 11 p) (cons 40 h)
                 (cons 1 s) '(72 . 1) '(73 . 2) (cons 62 col))))

(defun ed:textr (p s h col lay ang)                           ; text centred on p, turned to ang (kept readable)
  (if (> (cos ang) -1e-9) nil (setq ang (+ ang pi)))
  (if (and (< (abs (cos ang)) 1e-9) (< (sin ang) 0)) (setq ang (+ ang pi)))
  (entmake (list '(0 . "TEXT") (cons 8 lay) (cons 10 p) (cons 11 p) (cons 40 h) (cons 50 ang)
                 (cons 1 s) '(72 . 1) '(73 . 2) (cons 62 col))))
(defun ed:num (x / s)                                          ; 10.0 -> "10", 12.5 -> "12.5"
  (setq s (rtos x 2 1))
  (if (wcmatch s "*.0") (substr s 1 (- (strlen s) 2)) s))

(defun ed:line (p q col)
  (entmake (list '(0 . "LINE") '(8 . "AI Test Edges") (cons 10 p) (cons 11 q) (cons 62 col))))

(defun ed:pline (pl col lay)
  (entmake (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) (cons 62 col)
                         '(100 . "AcDbPolyline") (cons 90 (length pl)) '(70 . 1))
                   (mapcar '(lambda (p) (cons 10 p)) pl))))

;; ---------- edges ----------
;; edge = (index start end length unit-direction direction-degrees inward-normal partners)
;; partners = ((edge-index gap) ...) nearest first, nil when none
(defun ed:mkedges (pts sg / n i p q L u out)
  (setq n (length pts) i 0)
  (while (< i n)
    (setq p (nth i pts) q (nth (rem (1+ i) n) pts) L (distance p q)
          u (list (/ (- (car q) (car p)) L) (/ (- (cadr q) (cadr p)) L)))
    (setq out (cons (list i p q L u (ed:ang p q) (list (* sg (- (cadr u))) (* sg (car u))) nil) out))
    (setq i (1+ i)))
  (reverse out))

(defun ed:at2 (p u d) (list (+ (car p) (* d (car u))) (+ (cadr p) (* d (cadr u)))))   ; d along direction u from p

(defun ed:partners (e edl / o ta tb ov gap out)                ; edges on the other side running side by side
  (foreach o edl
    (if (and (/= (car o) (car e)) (< (ed:adiff (nth 5 e) (+ (nth 5 o) 180.0)) 0.5))   ; points the opposite way
      (progn
        (setq ta (ed:dot (nth 4 e) (ed:sub (nth 1 o) (nth 1 e)))
              tb (ed:dot (nth 4 e) (ed:sub (nth 2 o) (nth 1 e)))
              ov (- (min (nth 3 e) (max ta tb)) (max 0.0 (min ta tb)))            ; how much they sit side by side
              ;; straight across, measured in the middle of where they sit side by side (two edges a
              ;; little off parallel give a different width at each end: B35, 25154 19.84 / 20.00)
              gap (abs (ed:crs (nth 4 o) (ed:sub (ed:at2 (nth 1 e) (nth 4 e) (* 0.5 (+ (max 0.0 (min ta tb)) (min (nth 3 e) (max ta tb)))))
                                                 (nth 1 o)))))
        (if (and (> ov 1.0) (>= gap 2.0) (<= gap 60.0)) (setq out (cons (list (car o) gap) out))))))
  (vl-sort out '(lambda (x y) (< (cadr x) (cadr y)))))

;; cut corner size: the cut edge c joins edges d and s; the lines of d and s meet at X (the corner that was cut).
;; Returns (leg-on-d leg-on-s), or nil when d and s run parallel.
(defun ed:legs (edl c d s / A B ud us den x)
  (setq A (nth 1 (nth c edl)) B (nth 2 (nth c edl)))
  (if (= (rem (1+ c) (length edl)) d) (setq A (nth 2 (nth c edl)) B (nth 1 (nth c edl))))   ; A is the end shared with d
  (setq ud (nth 4 (nth d edl)) us (nth 4 (nth s edl)) den (ed:crs ud us))
  (if (> (abs den) 1e-6)
    (progn
      (setq x (/ (ed:crs (ed:sub B A) us) den)                  ; X = A + x * ud
            x (list (+ (car A) (* x (car ud))) (+ (cadr A) (* x (cadr ud)))))
      (list (distance x A) (distance x B) (distance A B)))))
(defun ed:round5 (x) (<= (abs (- x (* 5.0 (fix (+ (/ x 5.0) 0.5))))) 0.15))
(defun ed:tidy (x) (<= (abs (- x (* 2.5 (fix (+ (/ x 2.5) 0.5))))) 0.15))   ; whole 2.5 m (5 x 2.5, 5 x 5)
(defun ed:bigcut (lg)                                          ; a cut corner by size alone: legs 10 m or more, whole
  (and lg (>= (car lg) 9.9) (>= (cadr lg) 9.9)                 ; sizes (multiples of 5 m, as drafters lay them out: 10 x 10,
       (ed:round5 (car lg)) (ed:round5 (cadr lg))              ; 15 x 15, 20 x 15, 20 x 20), and the cut is the longest side
       (<= (car lg) (+ (caddr lg) 0.01)) (<= (cadr lg) (+ (caddr lg) 0.01))))
(defun ed:sz (lg) (strcat (rtos (max (car lg) (cadr lg)) 2 1) " x " (rtos (min (car lg) (cadr lg)) 2 1)))   ; bigger first (B39: 25420 "20x15")

(defun ed:toroad (edl k r / x)                                 ; angle between edge k and road edge r, 0..90
  (setq x (ed:adiff (nth 5 (nth k edl)) (nth 5 (nth r edl))))
  (if (> x 90.0) (- 180.0 x) x))

(defun ed:samew (edl i j csf)                                  ; do edges i and j share a width (any partner, within 0.1: B33)?
  (vl-some '(lambda (x) (vl-some '(lambda (y) (<= (abs (- (/ (cadr x) csf) (/ (cadr y) csf))) 0.1)) (ed:pr edl j)))
           (ed:pr edl i)))

;; width of edge i right at point p: the gap to the partner nearest p (a long edge can be across from a
;; 10 m road at one end and a 15 m bay at the other: only the one at p counts)
(defun ed:wAt (edl i p / best bd cov o a u L t0 tt q d)
  ;; first choice: a partner straight across from p (p lands on it); else the nearest one
  (foreach x (ed:pr edl i)
    (setq o (nth (car x) edl) a (nth 1 o) u (nth 4 o) L (nth 3 o)
          t0 (ed:dot u (ed:sub p a)) tt (max 0.0 (min L t0))
          q (list (+ (car a) (* tt (car u))) (+ (cadr a) (* tt (cadr u))))
          d (distance p q))
    (cond ((and (>= t0 -0.5) (<= t0 (+ L 0.5)))
           (if (or (not cov) (< d bd)) (setq bd d best (cadr x) cov T)))
          ((and (not cov) (or (null bd) (< d bd))) (setq bd d best (cadr x)))))
  best)
;; at the corner where edge i ends and edge f starts: is the width the same on both sides of the corner? (B32)
(defun ed:samewAt (edl i f csf / c wi wf)
  (setq c (nth 2 (nth i edl)) wi (ed:wAt edl i c) wf (ed:wAt edl f c))
  (and wi wf (<= (abs (- (/ wi csf) (/ wf csf))) 0.1)))

(defun ed:between (a p q / t1 t2)                              ; does direction a lie inside the turn from p to q?
  (setq t1 (ed:sdiff p a) t2 (ed:sdiff a q))
  (and (> (* t1 t2) 0.0) (> (abs t1) 1.0) (> (abs t2) 1.0)))

;; ---------- centreline length ----------
(defun ed:inside (p pl / n i a b c)                            ; is point p inside the closed list of points pl?
  (setq n (length pl) i 0)
  (while (< i n)
    (setq a (nth i pl) b (nth (rem (1+ i) n) pl))
    (if (and (/= (> (cadr a) (cadr p)) (> (cadr b) (cadr p)))
             (< (car p) (+ (car a) (/ (* (- (cadr p) (cadr a)) (- (car b) (car a))) (- (cadr b) (cadr a))))))
      (setq c (not c)))
    (setq i (1+ i)))
  c)

(defun ed:clipLen (a b pl / tot x)                               ; length of line a-b inside the closed list pl
  (setq tot 0.0)
  (foreach x (ed:segIn a b pl) (setq tot (+ tot (* (- (cadr x) (car x)) (distance a b)))))
  tot)

(defun ed:segIn (a b pl / d n i c e w den tt s ts out m)       ; parts of line a-b inside pl, as ((t0 t1) ...) with 0..1 along it
  (setq d (ed:sub b a) n (length pl) i 0 ts (list 0.0 1.0))
  (while (< i n)
    (setq c (nth i pl) e (ed:sub (nth (rem (1+ i) n) pl) c) den (ed:crs d e))
    (if (> (abs den) 1e-12)
      (progn
        (setq w (ed:sub c a) tt (/ (ed:crs w e) den) s (/ (ed:crs w d) den))
        (if (and (> tt 0.0) (< tt 1.0) (>= s 0.0) (<= s 1.0)) (setq ts (cons tt ts)))))
    (setq i (1+ i)))
  (setq ts (vl-sort ts '<))
  (while (cdr ts)
    (setq m (/ (+ (car ts) (cadr ts)) 2.0))
    (if (and (> (- (cadr ts) (car ts)) 1e-9) (ed:inside (list (+ (car a) (* m (car d))) (+ (cadr a) (* m (cadr d)))) pl))
      (setq out (cons (list (car ts) (cadr ts)) out)))
    (setq ts (cdr ts)))
  (reverse out))

(defun ed:at (a b u) (list (+ (car a) (* u (- (car b) (car a)))) (+ (cadr a) (* u (- (cadr b) (cadr a))))))

(defun ed:clipParts (cl pl / parts cur p0 p1 x)                  ; the pieces of open line cl inside pl: list of point lists
  (while (cdr cl)
    (foreach x (ed:segIn (car cl) (cadr cl) pl)
      (setq p0 (ed:at (car cl) (cadr cl) (car x)) p1 (ed:at (car cl) (cadr cl) (cadr x)))
      (if (and cur (< (distance (last cur) p0) 1e-6))
        (setq cur (append cur (list p1)))
        (progn (if cur (setq parts (cons cur parts))) (setq cur (list p0 p1)))))
    (setq cl (cdr cl)))
  (if cur (setq parts (cons cur parts)))
  (reverse parts))

(defun ed:partLabel (pts txt col / tot half acc a b L p r)     ; write txt along the part, at its middle, beside the line
  (setq tot 0.0 a pts)
  (while (cdr a) (setq tot (+ tot (distance (car a) (cadr a))) a (cdr a)))
  (setq half (/ tot 2.0) acc 0.0)
  (while (and (cdr pts) (not p))
    (setq a (car pts) b (cadr pts) L (distance a b))
    (if (and (> L 0.0) (>= (+ acc L) half))
      (setq p (ed:at a b (/ (- half acc) L)) r (angle a b))
      (setq acc (+ acc L) pts (cdr pts))))
  (if p
    (progn
      (if (and (> r (/ pi 2.0)) (<= r (* 1.5 pi))) (setq r (+ r pi)))      ; keep it readable
      (setq p (polar p (+ r (/ pi 2.0)) 1.5))
      (entmake (list '(0 . "TEXT") '(8 . "AI Test Centreline") (cons 10 p) (cons 11 p) '(40 . 2.0)
                     (cons 1 txt) (cons 50 r) '(72 . 1) '(73 . 1) (cons 62 col))))))

(defun ed:clsegs ( / ss i e v p q out arcs)                    ; straight pieces of the centreline (model space)
  (setq arcs 0)
  (if (setq ss (ssget "X" '((0 . "LINE,LWPOLYLINE") (8 . "Areas Linework-Text and Centreline") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (entget (ssname ss (setq i (1- i)))))
      (if (= (cdr (assoc 0 e)) "LINE")
        (setq out (cons (list (list (cadr (assoc 10 e)) (caddr (assoc 10 e))) (list (cadr (assoc 11 e)) (caddr (assoc 11 e)))) out))
        (progn
          (setq v nil)
          (foreach g e
            (cond ((= (car g) 10) (setq v (cons (list (cadr g) (caddr g)) v)))
                  ((and (= (car g) 42) (/= (cdr g) 0.0)) (setq arcs (1+ arcs)))))
          (setq v (reverse v))
          (if (= 1 (logand 1 (cdr (assoc 70 e)))) (setq v (append v (list (car v)))))
          (while (cdr v) (setq out (cons (list (car v) (cadr v)) out) v (cdr v)))))))
  (list out arcs))

(defun ed:xy (p) (strcat (rtos (car p) 2 2) "," (rtos (cadr p) 2 2)))
(defun ed:geom (pieces aug res cls csf gcl / fh)                   ; test bench only: pieces and centreline for a picture
  (if (setq fh (open (strcat (getenv "USERPROFILE") "\\Documents\\AreaInfo\\" (vl-filename-base (getvar "DWGNAME")) " - EDGES geom.txt") "w"))
    (progn
      (mapcar '(lambda (pc r) (write-line (strcat "P|" (itoa (car r)) "|" (cadr r) "|" (rtos (/ (caddr r) 10000.0 csf csf) 2 4) "|"
                                                   (rtos (cadddr r) 2 2) "|"
                                                   (apply 'strcat (mapcar '(lambda (y) (strcat (ed:xy (nth y aug)) " ")) pc))) fh))
              pieces res)
      (foreach s cls (write-line (strcat "C|" (ed:xy (car s)) " " (ed:xy (cadr s))) fh))
      (if gcl (write-line (strcat "G|" (apply 'strcat (mapcar '(lambda (y) (strcat (ed:xy y) " ")) gcl))) fh))
      (close fh))))

;; ---------- generated centreline ----------
;; Rule (Talha's drawing): the centreline goes through the middle of every line across the road:
;; split lines, bend lines (inner corner to outer corner), and at a cut corner the two lines from the
;; outer corner to the two ends of the cut. Straight from middle to middle (also through Variable
;; pieces), and out to the outline at both road ends.
(defun ed:mid (a b) (list (/ (+ (car a) (car b)) 2.0) (/ (+ (cadr a) (cadr b)) 2.0)))
;; points along the edge p-q with bulge b: p, then the points along the arc (not q); 0.4 deg or less apart
(defun ed:arcpts (p q b / th c k m u nn d cen r a0 j out)
  (if (< (abs b) 1e-9)
    (list p)
    (progn
      (setq th (* 4.0 (atan b)) c (distance p q)
            k (max 2 (fix (+ 1.0 (/ (abs (* th (/ 180.0 pi))) 0.4))))
            m (ed:mid p q) u (ed:unit p q) nn (list (- (cadr u)) (car u))
            d (/ (* 0.5 c (cos (/ th 2.0))) (sin (/ th 2.0)))
            cen (list (+ (car m) (* d (car nn))) (+ (cadr m) (* d (cadr nn))))
            r (distance cen p) a0 (angle cen p) j 1 out (list p))
      (while (< j k)
        (setq out (cons (polar cen (+ a0 (* th (/ (float j) k))) r) out) j (1+ j)))
      (reverse out))))

(defun ed:unit (a b / L) (setq L (distance a b)) (list (/ (- (car b) (car a)) L) (/ (- (cadr b) (cadr a)) L)))

(defun ed:outer (edl eb ea n)                                  ; corner on the other side, across from a lone edge between eb and ea
  (vl-some '(lambda (x) (vl-some '(lambda (y) (if (= (rem (1+ (car y)) n) (car x)) (nth 1 (nth (car x) edl))))
                                 (ed:pr edl ea)))
           (ed:pr edl eb)))

(defun ed:pos (p edl cum / out tt)                             ; how far round the outline p sits (nil if not on it)
  (foreach e edl
    (if (not out)
      (progn
        (setq tt (ed:dot (nth 4 e) (ed:sub p (nth 1 e))))
        (if (and (>= tt -0.02) (<= tt (+ (nth 3 e) 0.02)) (< (abs (ed:crs (nth 4 e) (ed:sub p (nth 1 e)))) 0.02))
          (setq out (+ (nth (car e) cum) (max 0.0 tt)))))))
  out)

;; returns (points cross-lines notes)
;; a stepped road end (B31, 25420): the end is two parallel edges pointing the same way with a jog between them,
;; the second farther out along the road. The road really ends at the far one: the centreline goes on from a
;; (last point; b = the one before) to the middle of the far edge, round the inside corner of the jog if the
;; straight line would leave the road. Returns the points to add, from a outwards, or nil.
(defun ed:stepEnd (a b r edl n / ids i k e1 e3 u near far c out)
  (setq ids nil i (car r))
  (setq ids (list i))
  (while (/= i (cadr r)) (setq i (rem (1+ i) n) ids (cons i ids)))
  (setq ids (reverse ids) u (ed:unit b a) k 0)
  (while (and (not out) (< (+ k 2) (length ids)))
    (setq e1 (nth (nth k ids) edl) e3 (nth (nth (+ k 2) ids) edl))
    (if (and (< (ed:adiff (nth 5 e1) (nth 5 e3)) 0.5)                                ; same direction
             (<= 45.0 (ed:adiff (nth 5 e1) (nth 5 (nth (nth (1+ k) ids) edl))) 135.0)) ; jog across
      (progn
        (if (> (ed:dot u (ed:sub (ed:mid (nth 1 e3) (nth 2 e3)) (ed:mid (nth 1 e1) (nth 2 e1)))) 0.0)
          (setq near e1 far e3 c (nth 2 e1))                       ; jog corner = where the near edge ends
          (setq near e3 far e1 c (nth 1 e3)))
        (setq far (ed:mid (nth 1 far) (nth 2 far)))
        (setq out (if (< (ed:clipLen a far pts) (- (distance a far) 0.5)) (list c far) (list far)))))
    (setq k (1+ k)))
  out)

(defun ed:posPt (s edl cum per / out tt)                         ; the point that sits s round the outline
  (setq s (rem (+ s per per) per))
  (foreach e edl
    (if (and (not out) (>= s (- (nth (car e) cum) 1e-9)) (<= s (+ (nth (car e) cum) (nth 3 e) 1e-9)))
      (setq tt (- s (nth (car e) cum))
            out (list (+ (car (nth 1 e)) (* tt (car (nth 4 e)))) (+ (cadr (nth 1 e)) (* tt (cadr (nth 4 e))))))))
  out)

;; a wide end that bends away (26105): the end edge is the one running across the road like the line
;; across the end (eb's end to ea's start). If the straight line out would leave through another edge,
;; walk halfway between the two sides of the end to the middle of the end edge, every 2 m or so (B38).
;; Returns the points from the road towards the end edge, or nil.
(defun ed:blobEnd (r hitk edl cum per n / ids i f best a u s1 d1 s2 d2 k j out fw2)
  (defun fw2 (a b) (rem (+ (- b a) per per) per))
  (setq ids (list (car r)) i (car r))
  (while (/= i (cadr r)) (setq i (rem (1+ i) n) ids (append ids (list i))))
  (setq u (ed:unit (nth 2 (nth (caddr r) edl)) (nth 1 (nth (cadddr r) edl))) best 999.0)
  (foreach x ids
    (setq a (ed:adiff (nth 5 (nth x edl)) (/ (* 180.0 (angle '(0 0) u)) pi)))
    (if (> a 90.0) (setq a (- 180.0 a)))
    (if (< a best) (setq best a f x)))
  (if (and f (< best 15.0) (/= f hitk) (member hitk ids) (/= f (car r)) (/= f (cadr r)))
    (progn
      (setq s1 (nth (car r) cum) d1 (fw2 s1 (nth f cum))
            s2 (nth (cadddr r) cum) d2 (fw2 (+ (nth f cum) (nth 3 (nth f edl))) s2)
            k (max 2 (fix (/ (max d1 d2) 2.0))) j 1)
      (while (<= j k)
        (setq out (cons (ed:mid (ed:posPt (+ s1 (* d1 (/ (float j) k))) edl cum per)
                                (ed:posPt (- s2 (* d2 (/ (float j) k))) edl cum per)) out)
              j (1+ j)))
      (reverse out))))

(defun ed:gencl (edl runs labs splits n csf ncuts / cum s per ends xl i f v hit x y c r1 r2 sL0 sR0 span fw ky ms out nts m h e p sp r sa sb oe dL dR k j)
  (setq s 0.0)
  (foreach e edl (setq cum (append cum (list s)) s (+ s (nth 3 e))))
  (setq per s)
  (defun fw (a b) (rem (+ (- b a) per per) per))                       ; distance going forward round the outline from a to b
  (setq ends (vl-remove-if-not '(lambda (r) (or (ed:isPr edl (caddr r) (cadddr r)) (ed:isPr edl (cadddr r) (caddr r)))) runs))
  (if (/= (length ends) 2)
    (list nil nil (list (strcat "CHECK: generated centreline needs two road ends, found " (itoa (length ends)))))
    (progn
      ;; lines across the road
      (foreach r ends (setq xl (cons (list (nth 2 (nth (caddr r) edl)) (nth 1 (nth (cadddr r) edl))) xl)))   ; the two ends
      (foreach sp splits (setq xl (cons (list (car sp) (cadr sp)) xl)))                                    ; split lines
      (setq i 0)
      (while (< i n)                                             ; bends: inner corner to outer corner
        (setq f (rem (1+ i) n) v (nth 2 (nth i edl)))
        (if (and (ed:pr edl i) (ed:pr edl f) (ed:samew edl i f csf)
                 (or (>= (ed:adiff (nth 5 (nth i edl)) (nth 5 (nth f edl))) 0.5)
                     (and (or (nth i src) (nth f src))             ; along a curve every corner is a small bend (B29)
                          (>= (ed:adiff (nth 5 (nth i edl)) (nth 5 (nth f edl))) 0.01))))
          (progn
            (setq hit nil)
            (foreach x (ed:pr edl i)
              (foreach y (ed:pr edl f)
                (cond (hit nil)
                      ((= (rem (1+ (car y)) n) (car x)) (setq hit T xl (cons (list v (nth 1 (nth (car x) edl))) xl)))
                      ((and (= (rem (+ (car y) 2) n) (car x)) (= (nth (rem (1+ (car y)) n) labs) "cut corner")) (setq hit T))
                      ((= (car y) (car x)) (setq hit T))          ; the other side runs straight on here
                      ;; across from a Variable bit (the other side widens there): its split lines cover it
                      ((vl-every '(lambda (k) (= (nth k labs) "variable"))
                                 (mapcar '(lambda (k) (rem (+ (car y) 1 k) n)) (ed:range (rem (+ (- (car x) (car y) 1) n) n))))
                       (setq hit T)))))
            (if (not hit) (setq nts (cons (strcat "CHECK: generated centreline: no corner across from the bend after edge " (itoa (1+ i))) nts)))))
        (setq i (1+ i)))
      (foreach r runs                                            ; cut corner at a bend: outer corner to both ends of the cut
        (if (and (= (car r) (cadr r)) (= (nth (car r) labs) "cut corner")
                 (setq c (ed:outer edl (caddr r) (cadddr r) n)))
          (setq xl (cons (list c (nth 1 (nth (car r) edl))) (cons (list c (nth 2 (nth (car r) edl))) xl)))))
      ;; cut corner where the road narrows: from the point across to both ends of the cut
      (foreach x ncuts (setq xl (cons (list (car x) (cadr x)) (cons (list (car x) (caddr x)) xl))))
      ;; put them in order along the road: distance from end 1 along one side plus along the other side
      (setq r1 (car ends) r2 (cadr ends)
            sL0 (nth (cadddr r1) cum)
            sR0 (+ (nth (caddr r1) cum) (nth 3 (nth (caddr r1) edl)))
            span (fw sL0 (+ (nth (caddr r2) cum) (nth 3 (nth (caddr r2) edl)))))
      (foreach x xl
        (setq ky 0.0 sa nil sb nil)
        (foreach p (list (car x) (cadr x))
          (if (setq s (ed:pos p edl cum))
            (if (<= (fw sL0 s) (+ span 0.01))
              (setq ky (+ ky (fw sL0 s)) sa s)                       ; on side L (runs forward from end 1)
              (setq ky (+ ky (fw s sR0)) sb s))))                    ; on side R (runs back from end 1)
        (setq ms (cons (list ky (ed:mid (car x) (cadr x)) sa sb) ms)))
      (foreach x (vl-sort ms '(lambda (a b) (< (car a) (car b))))
        (if (not (vl-some '(lambda (q) (< (distance (cadr q) (cadr x)) 0.05)) oe)) (setq oe (cons x oe))))
      (setq oe (reverse oe) out nil)
      ;; where the straight line from one middle to the next would leave the road (a long Variable stretch
      ;; with nothing across it), follow the middle of the road instead: halfway between the two sides,
      ;; every 2 m or so (B30)
      (while oe
        (setq x (car oe) out (cons (cadr x) out))
        (if (and (cadr oe) (caddr x) (cadddr x) (caddr (cadr oe)) (cadddr (cadr oe))
                 (< (ed:clipLen (cadr x) (cadr (cadr oe)) pts) (- (distance (cadr x) (cadr (cadr oe))) 0.5)))
          (progn
            (setq y (cadr oe) dL (fw (caddr x) (caddr y)) dR (fw (cadddr y) (cadddr x))
                  k (max 2 (fix (/ (max dL dR) 2.0))) j 1)
            (while (< j k)
              (setq out (cons (ed:mid (ed:posPt (+ (caddr x) (* dL (/ (float j) k))) edl cum per)
                                      (ed:posPt (- (cadddr x) (* dR (/ (float j) k))) edl cum per)) out)
                    j (1+ j)))))
        (setq oe (cdr oe)))
      (setq out (reverse out))
      ;; out to the outline at an end made of more than one edge (cut corners, rounded or narrowing end)
      ;; (a stepped end, B31: carried on round the inside corner of the jog to the middle of the far end)
      (if (and (cdr out) (/= (car r1) (cadr r1)))
        (if (setq h (ed:stepEnd (car out) (cadr out) r1 edl n))
          (setq out (append (reverse h) out))
          (if (setq h (ed:ray (car out) (ed:unit (cadr out) (car out)) 0.01 edl))
            (if (setq m (ed:blobEnd r1 (cadr h) edl cum per n))
              (setq out (append (reverse m) out))
              (setq out (cons (caddr h) out))))))
      (if (and (cdr out) (/= (car r2) (cadr r2)))
        (progn
          (setq m (reverse out))
          (if (setq h (ed:stepEnd (car m) (cadr m) r2 edl n))
            (setq out (append out h))
            (if (setq h (ed:ray (car m) (ed:unit (cadr m) (car m)) 0.01 edl))
              (if (setq m (ed:blobEnd r2 (cadr h) edl cum per n))
                (setq out (append out m))
                (setq out (append out (list (caddr h)))))))))
      (list out xl (reverse nts)))))

(defun ed:opl (pl col lay)                                     ; open polyline
  (entmake (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) (cons 62 col)
                         '(100 . "AcDbPolyline") (cons 90 (length pl)) '(70 . 0))
                   (mapcar '(lambda (p) (cons 10 p)) pl))))

(defun ed:plLen (cl pl / t2)                                   ; length of the open line cl inside the closed list pl
  (setq t2 0.0)
  (while (cdr cl) (setq t2 (+ t2 (ed:clipLen (car cl) (cadr cl) pl)) cl (cdr cl)))
  t2)

;; does the edge a-b lie along a line or polyline on layer lay (its quarter, middle and three-quarter
;; points all on one segment)? Read only.
(defun ed:along (a b lay / ss i e ed p q segs hit f)
  (setq f '(lambda (u) (list (+ (car a) (* u (- (car b) (car a)))) (+ (cadr a) (* u (- (cadr b) (cadr a)))))))
  (if (setq ss (ssget "X" (list '(0 . "LINE,LWPOLYLINE") (cons 8 lay))))
    (progn
      (setq i 0)
      (while (and (not hit) (< i (sslength ss)))
        (setq e (ssname ss i) i (1+ i) ed (entget e) segs nil)
        (if (= (cdr (assoc 0 ed)) "LINE")
          (setq segs (list (list (cdr (assoc 10 ed)) (cdr (assoc 11 ed)))))
          (progn
            (setq p nil)
            (foreach g ed (if (= (car g) 10) (setq p (cons (list (cadr g) (caddr g)) p))))
            (setq p (reverse p) segs (mapcar 'list p (cdr p)))
            (if (= 1 (logand 1 (cdr (assoc 70 ed)))) (setq segs (cons (list (last p) (car p)) segs)))))
        (setq hit (vl-some '(lambda (s / l)
                              (setq l (distance (car s) (cadr s)))
                              (and (> l 0.001)
                                   (vl-every '(lambda (u / q)
                                                (setq q (apply f (list u)))
                                                (< (abs (- (+ (distance (car s) q) (distance q (cadr s))) l)) 0.02))
                                             '(0.25 0.5 0.75))))
                           segs)))))
  hit)

(defun ed:pr (edl i) (nth 7 (nth i edl)))                      ; partners of edge i
(defun ed:nextPr (edl i d n / k j r)                            ; nearest edge with partners before (d -1) or after (d 1) edge i
  (setq k 1)
  (while (and (not r) (< k n))
    (setq j (rem (+ i (* d k) n n) n))
    (if (ed:pr edl j) (setq r j))
    (setq k (1+ k)))
  r)
(defun ed:isPr (edl i j) (assoc j (ed:pr edl i)))              ; is j a partner of i: (j gap) or nil
(defun ed:gap (edl i) (cadr (car (ed:pr edl i))))              ; nearest gap of edge i (grid)

;; nearest place a ray from pt in direction d meets the outline, beyond tmin: (distance edge-index point)
(defun ed:ray (pt d tmin edl / best o v den w tt s2)
  (foreach o edl
    (setq v (ed:sub (nth 2 o) (nth 1 o)) den (ed:crs d v))
    (if (> (abs den) 1e-9)
      (progn
        (setq w (ed:sub (nth 1 o) pt) tt (/ (ed:crs w v) den) s2 (/ (ed:crs w d) den))
        (if (and (> tt tmin) (>= s2 -1e-6) (<= s2 (+ 1.0 1e-6)) (or (null best) (< tt (car best))))
          (setq best (list tt (car o) (list (+ (car pt) (* tt (car d))) (+ (cadr pt) (* tt (cadr d))))))))))
  best)

(defun ed:snap (pt pts / b bd d)                               ; move to a corner if one is within 0.5 m
  (setq b pt bd 0.5)
  (foreach v pts (if (< (setq d (distance v pt)) bd) (setq bd d b v)))
  b)

(defun ed:addsplit (splits a b why pts / ia ib n)
  (setq a (ed:snap a pts) b (ed:snap b pts) n (length pts)
        ia (vl-position a pts) ib (vl-position b pts))
  (cond
    ((< (distance a b) 0.01) splits)
    ((and ia ib (or (= ib (rem (1+ ia) n)) (= ia (rem (1+ ib) n)))) splits)   ; just an edge of the outline
    ((vl-some '(lambda (s) (or (and (< (distance (car s) a) 0.01) (< (distance (cadr s) b) 0.01))
                               (and (< (distance (car s) b) 0.01) (< (distance (cadr s) a) 0.01)))) splits)
     splits)
    (T (append splits (list (list a b why))))))

(defun ed:vid (pt aug / k b bd d)                              ; which corner of the outline (with split points added)
  (setq k 0 b -1 bd 0.01)
  (foreach v aug (if (< (setq d (distance v pt)) bd) (setq bd d b k)) (setq k (1+ k)))
  b)

(defun ed:seg (pc x y / N o z)                                 ; corners of piece pc from position x round to y
  (setq N (length pc) z x)
  (while (/= z y) (setq o (cons (nth z pc) o) z (rem (1+ z) N)))
  (reverse (cons (nth y pc) o)))

;; width of a piece: sides running together at one width -> "20.00", otherwise "Variable"
(defun ed:classify (pc aug orig labs csf / m pe z k k2 a b L ws bad g ta tb ov gap)
  (setq m (length aug) z 0)
  (while (< z (length pc))
    (setq k (nth z pc) k2 (nth (rem (1+ z) (length pc)) pc))
    (if (= k2 (rem (1+ k) m))                                  ; follows the outline (not a split line)
      (progn
        (setq a (nth k aug) b (nth k2 aug) L (distance a b))
        (if (> L 0.5)
          (setq pe (cons (list a b L (list (/ (- (car b) (car a)) L) (/ (- (cadr b) (cadr a)) L)) (ed:ang a b) (nth k orig)) pe)))))
    (setq z (1+ z)))
  (foreach e pe
    (setq g nil)
    (foreach o pe
      (if (and (not (equal o e)) (< (ed:adiff (nth 4 e) (+ (nth 4 o) 180.0)) 0.5))
        (progn
          (setq ta (ed:dot (nth 3 e) (ed:sub (car o) (car e)))
                tb (ed:dot (nth 3 e) (ed:sub (cadr o) (car e)))
                ov (- (min (nth 2 e) (max ta tb)) (max 0.0 (min ta tb)))
                gap (abs (ed:crs (nth 3 o) (ed:sub (ed:at2 (car e) (nth 3 e) (* 0.5 (+ (max 0.0 (min ta tb)) (min (nth 2 e) (max ta tb)))))
                                                   (car o)))))      ; middle of the overlap (B35)
          (if (and (> ov 1.0) (>= gap 2.0) (<= gap 60.0) (or (null g) (< gap g))) (setq g gap)))))
    (cond (g (setq ws (cons (/ g csf) ws)))
          ((member (nth (nth 5 e) labs) '("cut corner" "end" "step")))
          ;; a piece of a curved side that carries on past the other side (B29): part of that side
          ((and (nth (nth 5 e) src) (ed:pr edl (nth 5 e))))
          (T (setq bad T))))
  ;; widths within 0.1 m are the same width, named after the whole metre if within 0.1 of it (14.91, 14.98,
  ;; 15.01 -> 15.00: B33)
  (if (and (not bad) ws (vl-every '(lambda (x) (<= (abs (- x (car ws))) 0.1)) ws))
    (progn
      (setq g (/ (apply '+ ws) (length ws)))
      (if (<= (abs (- g (fix (+ g 0.5)))) 0.1) (setq g (float (fix (+ g 0.5)))))
      (rtos g 2 2))
    "Variable"))

;; ---------- the command ----------
(defun c:EDGES ( / sel ed raw pts arcs n i j k p q e o csf sgn edl doc labs p0 gs ge runs r len ids
                   eb ea pv nx off isend be ae hit cut endi pA qB w h1 h2 splits notes f oe of cc h
                   aug orig on tt m pieces a b pc ia ib s1 s2 res pl wd cols col rows lines dir fn fh x g chg used h3 h4 mids cands own cls clarcs tH tA tL hh aa ll gcl gxl dl y ncuts cutsz lg stub stubwd tends blg rep src sq c2c)
  (setq sel (entsel "\nPick the Prop-AR outline (polyline): "))
  (cond
    ((null sel) (princ "\nNothing picked."))
    ((/= (cdr (assoc 0 (setq ed (entget (car sel))))) "LWPOLYLINE")
     (princ "\nThat is not a polyline."))
    ((< (length (vl-remove-if-not '(lambda (g) (= (car g) 10)) ed)) 3)
     (princ "\nThat polyline has fewer than 3 corners: nothing to split."))
    (T
     ;; corners of the polyline, without repeated points
     ;; an arc edge is followed in short straight pieces (0.4 deg or less each), so the two sides of a
     ;; curved road stay side by side all the way round (B29)
     (setq raw '() blg '() arcs 0 rep 0 src nil)
     (foreach g ed
       (cond ((= (car g) 10) (setq raw (cons (list (cadr g) (caddr g)) raw) blg (cons 0.0 blg)))
             ((= (car g) 42) (setq blg (cons (cdr g) (cdr blg))) (if (/= (cdr g) 0.0) (setq arcs (1+ arcs))))))
     (setq raw (reverse raw) blg (reverse blg) pts '() i 0)
     (while (< i (length raw))
       (setq q (nth (rem (1+ i) (length raw)) raw))
       (if (> (distance (nth i raw) q) 0.001)
         (progn
           (setq y (ed:arcpts (nth i raw) q (nth i blg))
                 pts (append (reverse y) pts))
           ;; which arc each piece came from (nil = a straight edge)
           (foreach x y (setq src (cons (if (< (abs (nth i blg)) 1e-9) nil i) src))))
         (setq rep (1+ rep)))
       (setq i (1+ i)))
     (setq pts (reverse pts) src (reverse src) n (length pts))

     ;; scale factor: blank drawings have no USERR1, so ask
     (setq csf (getvar "USERR1"))
     (if (not (and (> csf 0.99) (< csf 1.01)))
       (progn
         (setq csf (getreal "\nScale factor (CSF) of the job <1.0 = show grid numbers>: "))
         (if (not csf) (setq csf 1.0))))

     ;; which way round the outline goes (so "inward" is known)
     (setq sgn 0.0 i 0)
     (while (< i n)
       (setq sgn (+ sgn (ed:crs (nth i pts) (nth (rem (1+ i) n) pts))) i (1+ i)))
     (setq sgn (if (> sgn 0.0) 1.0 -1.0))

     ;; ---- 1. edges and partners ----
     (setq edl (ed:mkedges pts sgn))
     (setq edl (mapcar '(lambda (e) (ed:setn e 7 (ed:partners e edl))) edl))
     ;; a piece of an arc with nothing straight across (the outer side of a bend carries on past the
     ;; inner side) is still that curved side: it takes the partner of the nearest piece of the same arc (B29)
     (setq edl (mapcar '(lambda (e / s0 best)
                          (if (and (null (nth 7 e)) (setq s0 (nth (car e) src)))
                            (progn
                              (foreach o edl
                                (if (and (= (nth (car o) src) s0) (nth 7 o)
                                         (or (null best) (< (abs (- (car o) (car e))) (abs (- (car best) (car e))))))
                                  (setq best o)))
                              (if best (ed:setn e 7 (nth 7 best)) e))
                            e))
                       edl))
     ;; and the other way round: the edge across lists those pieces too (after its own partners)
     (setq edl (mapcar '(lambda (e / add)
                          (foreach o edl
                            (if (and (nth (car o) src) (assoc (car e) (nth 7 o)) (not (assoc (car o) (nth 7 e))))
                              (setq add (cons (list (car o) (cadr (assoc (car e) (nth 7 o)))) add))))
                          (if add (ed:setn e 7 (append (nth 7 e) (reverse add))) e))
                       edl))
     ;; T-junction (B28): an edge whose nearest road sides before and after it are partners of each
     ;; other (the two sides of a road arm, crossing it at 45-135 deg) closes that arm: it is a road
     ;; end, not a side. Only when the edge "across" from it already has a nearer partner (the road
     ;; that edge belongs to is narrower), so a plain rectangle (B27) is not touched. 25305: edge 16.
     (setq tends nil i 0)
     (while (< i n)
       (if (ed:pr edl i)
         (progn
           (setq pv (ed:nextPr edl i -1 n) nx (ed:nextPr edl i 1 n))
           (if (and pv nx (/= pv nx) (ed:isPr edl pv nx)
                    (<= 45.0 (abs (ed:sdiff (nth 5 (nth i edl)) (nth 5 (nth pv edl)))) 135.0)
                    (<= 45.0 (abs (ed:sdiff (nth 5 (nth i edl)) (nth 5 (nth nx edl)))) 135.0)
                    (vl-some '(lambda (b)
                                (vl-some '(lambda (c) (and (/= (car c) i) (< (cadr c) (- (cadr b) 0.5))))
                                         (ed:pr edl (car b))))
                             (ed:pr edl i)))
             (setq tends (cons i tends)))))
       (setq i (1+ i)))
     (foreach i tends
       (setq edl (mapcar '(lambda (e) (if (= (car e) i)
                                        (ed:setn e 7 nil)
                                        (ed:setn e 7 (vl-remove-if '(lambda (p) (= (car p) i)) (nth 7 e)))))
                         edl)
             notes (append notes (list (strcat "T-junction: edge " (itoa (1+ i))
                                               " closes a road arm (the edges either side of it are that arm's two sides), so it is a road end (B28)")))))

     ;; a width close to a whole 5 m (10, 15, 20 ...) but more than 0.1 m off it is probably a drawing slip:
     ;; say so (the piece stays Variable until the drawing is fixed: B35, 25154 19.54)
     (foreach e edl
       (foreach x (nth 7 e)
         (if (< (car e) (car x))
           (progn
             (setq w (/ (cadr x) csf) y (* 5.0 (fix (+ (/ w 5.0) 0.5))))
             (if (and (> (abs (- w y)) 0.1) (<= (abs (- w y)) 1.0))
               (setq notes (append notes (list (strcat "CHECK: edges " (itoa (1+ (car e))) " and " (itoa (1+ (car x)))
                                                       " are " (rtos w 2 2) " m apart, close to " (rtos y 2 2)
                                                       " but not it: is the drawing off?")))))))))

     ;; ---- 2. labels and split lines ----
     (setq labs (mapcar '(lambda (e) (if (nth 7 e) "side" "variable")) edl))
     (setq p0 nil i 0)
     (while (and (< i n) (not p0)) (if (ed:pr edl i) (setq p0 i)) (setq i (1+ i)))
     ;; runs of edges with no partner: (first last edge-before edge-after)
     (if p0
       (progn
         (setq k 1 gs nil)
         (while (<= k n)
           (setq j (rem (+ p0 k) n))
           (if (not (ed:pr edl j))
             (progn (if (not gs) (setq gs j)) (setq ge j))
             (if gs (setq runs (append runs (list (list gs ge (rem (+ gs n -1) n) j))) gs nil)))
           (setq k (1+ k)))))

     ;; corners where the width changes at a bend (two edges with partners, no width in common)
     (setq i 0 chg nil used nil)
     (while (< i n)
       (setq f (rem (1+ i) n))
       (if (and (ed:pr edl i) (ed:pr edl f) (not (ed:samewAt edl i f csf)))
         (setq chg (cons (nth 2 (nth i edl)) chg)))
       (setq i (1+ i)))

     (foreach r runs
       (setq gs (car r) ge (cadr r) eb (caddr r) ea (cadddr r)
             len (1+ (rem (+ (- ge gs) n) n)) ids '() k 0)
       (while (< k len) (setq ids (append ids (list (rem (+ gs k) n))) k (1+ k)))
       (setq isend (cond ((ed:isPr edl eb ea)) ((ed:isPr edl ea eb))))   ; (partner gap) or nil
       (setq pv (nth eb edl) nx (nth ea edl))
       (cond
         ;; cut corner at a bend: one edge on its own where the road turns (5 deg or more), pointing
         ;; inside the turn (halfway for 10 x 10, not for 10 x 15), same width before and after
         ((and (= len 1) (not isend)
               (>= (abs (ed:sdiff (nth 5 pv) (nth 5 nx))) 5.0)
               (ed:between (nth 5 (nth gs edl)) (nth 5 pv) (nth 5 nx))
               (ed:samew edl eb ea csf))
          (setq labs (ed:setn labs gs "cut corner")))
         ;; cut corner at a bend where the width changes (B26): it goes with the narrower road.
         ;; Split from the outer corner to the end of the cut on the wider road's side.
         ((and (= len 1) (not isend)
               (>= (abs (ed:sdiff (nth 5 pv) (nth 5 nx))) 5.0)
               (ed:between (nth 5 (nth gs edl)) (nth 5 pv) (nth 5 nx))
               (setq cc (ed:outer edl eb ea n)))
          (setq labs (ed:setn labs gs "cut corner") used (cons cc used)
                splits (ed:addsplit splits cc (if (> (ed:gap edl eb) (ed:gap edl ea)) (nth 1 (nth gs edl)) (nth 2 (nth gs edl)))
                                    "width change at a cut corner: outer corner to the cut (goes with the narrower road)" pts)))
         ;; cut corner where the road narrows without turning (26070: 10 x 10, 20 -> 10; 26013: 5 x 2.5,
         ;; 20 -> 15): one edge on its own, a fixed width before and after, the edges before and after run
         ;; the same way (under 5 deg), and the cut runs along the road no more than the narrower road is
         ;; wide (B37, replaces B25: real Variable stretches run 15.9 m and more). Sizes that are not whole
         ;; 2.5 m get a CHECK note. It goes with the narrower road (B26): split from the wide end of the
         ;; cut to the point straight across from its narrow end.
         ((and (= len 1) (not isend)
               (< (ed:adiff (nth 5 pv) (nth 5 nx)) 5.0)
               (not (ed:samew edl eb ea csf))
               (setq x (ed:sub (nth 2 (nth gs edl)) (nth 1 (nth gs edl))))
               (setq lg (list (abs (ed:dot x (nth 4 pv))) (abs (ed:crs x (nth 4 pv))) (distance (nth 1 (nth gs edl)) (nth 2 (nth gs edl)))))
               (> (cadr lg) 0.5) (> (car lg) 0.5)                     ; a slant, not a step (square across)
               (<= (car lg) (+ (min (ed:gap edl eb) (ed:gap edl ea)) 0.01)))
          (setq labs (ed:setn labs gs "cut corner") cutsz (cons (cons gs (ed:sz lg)) cutsz))
          (if (not (and (ed:tidy (/ (car lg) csf)) (ed:tidy (/ (cadr lg) csf))))
            (setq notes (append notes (list (strcat "CHECK: short slant at edge " (itoa (1+ gs)) " is a cut corner of "
                                                    (rtos (/ (car lg) csf) 2 1) " x " (rtos (/ (cadr lg) csf) 2 1)
                                                    ", not whole 2.5 m: is the drawing off? (B37)")))))
          (if (> (ed:gap edl eb) (ed:gap edl ea))
            (setq pA (nth 1 (nth gs edl)) qB (nth 2 (nth gs edl)) h (ed:ray qB (nth 6 nx) 0.01 edl))
            (setq pA (nth 2 (nth gs edl)) qB (nth 1 (nth gs edl)) h (ed:ray qB (nth 6 pv) 0.01 edl)))
          ;; both sides narrow here (a short slant facing this one, 26013): one line straight across
          ;; between the two wide ends, both cut corners go with the narrower road (B37)
          (if (and h (vl-some '(lambda (j) (and (not (ed:pr edl j))            ; lands on a slant, or on its end
                                                (or (= j (cadr h)) (< (distance (caddr h) (nth 1 (nth j edl))) 0.05)
                                                    (< (distance (caddr h) (nth 2 (nth j edl))) 0.05))))
                              (list (cadr h) (rem (+ (cadr h) n -1) n) (rem (1+ (cadr h)) n)))
                   (setq h2 (ed:ray pA (nth 6 (if (> (ed:gap edl eb) (ed:gap edl ea)) pv nx)) 0.01 edl)))
            (setq splits (ed:addsplit splits pA (caddr h2) "both sides narrow: straight across between the wide ends of the two cut corners (they go with the narrower road)" pts)
                  h nil h2 T))
          (if (= h2 T)
            (setq h2 nil)
          (if h
            (setq splits (ed:addsplit splits pA (caddr h) "width change at a cut corner: wide end of the cut to straight across from its narrow end (goes with the narrower road)" pts)
                  ncuts (cons (list (caddr h) pA qB) ncuts))
            (setq notes (append notes (list (strcat "CHECK: nothing straight across from the cut corner at edge " (itoa (1+ gs)))))))))
         ;; any other edge on its own that cuts off a corner of 10 m or more (25305: 10 x 10 sticking out
         ;; where the road meets the old road): a cut corner, it goes with the piece it is in
         ((and (= len 1) (not isend) (ed:bigcut (setq lg (ed:legs edl gs eb ea))))
          (setq labs (ed:setn labs gs "cut corner") cutsz (cons (cons gs (ed:sz lg)) cutsz)))
         ;; road end
         (isend
          (cond
            ;; a single end edge: just the end, unless it is a funnel (under 25 deg to the road and longer
            ;; than the road is wide) closing to a point: then split square across from the last
            ;; full-width corner and the funnel is Variable (B25, B34: 25407)
            ((= len 1)
             (setq labs (ed:setn labs gs "end") be (nth eb edl) ae (nth ea edl) pA (nth 2 be) qB (nth 1 ae) w (cadr isend))
             (if (and (< (ed:toroad edl gs eb) 25.0)
                      (> (* (nth 3 (nth gs edl)) (cos (* pi (/ (ed:toroad edl gs eb) 180.0)))) w))
               (progn
                 (setq h3 (ed:ray pA (nth 6 be) 0.01 edl) h4 (ed:ray qB (nth 6 ae) 0.01 edl))
                 (if (and h3 (not (member (cadr h3) (list eb ea)))) (setq h3 nil))
                 (if (and h4 (not (member (cadr h4) (list eb ea)))) (setq h4 nil))
                 (cond
                   ((and h3 (>= (ed:adiff (nth 5 (nth gs edl)) (nth 5 ae)) 135.0))   ; the point is at qB
                    (setq splits (ed:addsplit splits pA (caddr h3) "end: square across from the last full-width corner (funnel)" pts)))
                   ((and h4 (>= (ed:adiff (nth 5 be) (nth 5 (nth gs edl))) 135.0))   ; the point is at pA
                    (setq splits (ed:addsplit splits qB (caddr h4) "end: square across from the last full-width corner (funnel)" pts)))))))
            (T
             ;; end cut corner: the side carried straight on lands on a corner of the end
             (setq be (nth eb edl) ae (nth ea edl) hit nil k 0)
             (foreach x (ed:take ids (1- len))
               (setq k (1+ k) pA (nth 2 (nth x edl)))
               (if (and (not hit) (> (ed:dot (nth 4 be) (ed:sub pA (nth 2 be))) 1.0)
                        (< (abs (ed:crs (nth 4 be) (ed:sub pA (nth 2 be)))) 0.05))
                 (setq hit k)))
             (if hit
               (setq cut (ed:take ids hit) endi (ed:drop ids hit))
               (progn
                 (setq k (1- len) w (list (- (car (nth 4 ae))) (- (cadr (nth 4 ae)))))
                 (while (and (not hit) (>= k 1))
                   (setq pA (nth 1 (nth (nth k ids) edl)))
                   (if (and (> (ed:dot w (ed:sub pA (nth 1 ae))) 1.0)
                            (< (abs (ed:crs w (ed:sub pA (nth 1 ae)))) 0.05))
                     (setq hit k)
                     (setq k (1- k))))
                 (if hit (setq cut (ed:drop ids hit) endi (ed:take ids hit)))))
             ;; end cut corner that sticks out (25305 10 x 10, 25420 20 x 15): the edge next to a side
             ;; cuts off a triangle with legs of 10 m or more against the end edge beside it
             (if (not hit)
               (progn
                 (setq cut nil)
                 (if (ed:bigcut (setq lg (ed:legs edl ge (nth (- len 2) ids) ea))) (setq cut (list ge) cutsz (cons (cons ge (ed:sz lg)) cutsz)))
                 (if (and (not (and cut (= len 2))) (ed:bigcut (setq lg (ed:legs edl gs (cadr ids) eb))))
                   (setq cut (cons gs cut) cutsz (cons (cons gs (ed:sz lg)) cutsz)))
                 (if cut (setq hit T endi (vl-remove-if '(lambda (y) (member y cut)) ids)))))
             (if hit
               (progn
                 (foreach x cut (setq labs (ed:setn labs x "cut corner")))
                 (foreach x endi (setq labs (ed:setn labs x "end"))))
               (progn
                 ;; no cut corner. If an end edge runs nearly along the road (under 25 deg), the road
                 ;; keeps narrowing there: split that bit off as Variable. Otherwise it is just the end.
                 (foreach x ids (setq labs (ed:setn labs x "end")))
                 (setq pA (nth 2 be) qB (nth 1 ae) w (cadr isend))
                 (cond
                   ((not (vl-some '(lambda (y) (and (< (ed:toroad edl y eb) 25.0)
                                                    (> (* (nth 3 (nth y edl)) (cos (* pi (/ (ed:toroad edl y eb) 180.0)))) w)))
                                   ids)) nil)
                   ;; standard (B23): corner to corner between the last corners of the two sides,
                   ;; unless one of them is the pointed tip of the road (outline turns back over 135 deg)
                   ((and (< (ed:adiff (nth 5 be) (nth 5 (nth gs edl))) 135.0)
                         (< (ed:adiff (nth 5 (nth ge edl)) (nth 5 ae)) 135.0))
                    (setq splits (ed:addsplit splits pA qB "end: corner to corner" pts)))
                   ((and (setq h1 (ed:ray qB (list (- (car (nth 4 (nth ge edl)))) (- (cadr (nth 4 (nth ge edl)))))
                                          (+ (nth 3 (nth ge edl)) 0.01) edl))
                         (<= (car h1) (* 1.5 w)) (member (cadr h1) (list eb ea)))
                    (setq splits (ed:addsplit splits qB (caddr h1) (strcat "end: edge " (itoa (1+ ge)) " carried across") pts)))
                   ((and (setq h2 (ed:ray pA (nth 4 (nth gs edl)) (+ (nth 3 (nth gs edl)) 0.01) edl))
                         (<= (car h2) (* 1.5 w)) (member (cadr h2) (list eb ea)))
                    (setq splits (ed:addsplit splits pA (caddr h2) (strcat "end: edge " (itoa (1+ gs)) " carried across") pts)))
                   ((progn
                      (setq h3 (ed:ray pA (nth 6 be) 0.01 edl) h4 (ed:ray qB (nth 6 ae) 0.01 edl))
                      (if (and h3 (not (member (cadr h3) (list eb ea)))) (setq h3 nil))
                      (if (and h4 (not (member (cadr h4) (list eb ea)))) (setq h4 nil))
                      (or h3 h4))
                    (if (and h4 (or (null h3) (< (ed:dot (nth 4 be) (ed:sub qB pA)) 0.0)))
                      (setq splits (ed:addsplit splits qB (caddr h4) "end: square across from the last full-width corner" pts))
                      (setq splits (ed:addsplit splits pA (caddr h3) "end: square across from the last full-width corner" pts))))
                   (T (setq notes (append notes (list (strcat "CHECK: could not split off the end at edges "
                                                              (itoa (1+ gs)) "-" (itoa (1+ ge)))))))))))))
         ;; width change in the middle: square across at both ends of the run
         (T
          ;; a run square across the road (80 deg or more) is a step: no length along the road
          (if (vl-every '(lambda (y) (>= (ed:toroad edl y eb) 80.0)) ids)
            (foreach y ids (setq labs (ed:setn labs y "step"))))
          ;; split after all runs are known (needs the corners of the other runs)
          (setq mids (cons (list eb ea ids) mids)))))

     ;; width change in the middle: from the full-width corner at each end of the run, straight across.
     ;; If a corner of the other side is within half the width of where that line lands (where its
     ;; width changes at a bend, or where it starts narrowing), go corner to corner to it (B23).
     (setq cands chg)
     (foreach r mids
       (foreach y (caddr r)
         (setq cands (cons (nth 1 (nth y edl)) (cons (nth 2 (nth y edl)) cands)))))
     (foreach r mids
       (setq eb (car r) ea (cadr r) ids (caddr r)
             own (cons (nth 2 (nth (last ids) edl)) (mapcar '(lambda (y) (nth 1 (nth y edl))) ids)))
       (foreach x (list (list (nth 2 (nth eb edl)) (nth eb edl)) (list (nth 1 (nth ea edl)) (nth ea edl)))
         (if (setq h (ed:ray (car x) (nth 6 (cadr x)) 0.01 edl))
           (progn
             (setq cc nil w (* 0.5 (car h)))
             (foreach y cands
               (if (and (not (vl-some '(lambda (o) (equal y o 0.01)) own)) (<= (distance y (caddr h)) w))
                 (setq cc y w (distance y (caddr h)))))
             (if cc
               (setq splits (ed:addsplit splits (car x) cc "width change: corner to corner (the other side changes width here)" pts)
                     used (cons cc used))
               (setq splits (ed:addsplit splits (car x) (caddr h) "width change: square across" pts))))
           (setq notes (append notes (list (strcat "CHECK: nothing straight across from edge " (itoa (1+ (car (cadr x)))))))))))

     ;; width change at a bend between two edges that both have partners: corner to corner
     ;; Corner-to-corner lines go in first. A square-across line from a corner that a
     ;; corner-to-corner line already reaches is dropped: two lines from one corner leave a
     ;; sliver between them (26011); the bay keeps it (B36).
     (setq i 0 sq nil c2c nil)
     (while (< i n)
       (setq f (rem (1+ i) n))
       (if (and (ed:pr edl i) (ed:pr edl f)
                (not (ed:samewAt edl i f csf))                 ; the width right at the corner changes here (B32)
                (not (member (nth 2 (nth i edl)) used)))       ; not already joined to a Variable run
         (progn
           (setq oe (car (car (ed:pr edl i))) of (car (car (ed:pr edl f))) cc nil)
           (cond ((= (rem (1+ of) n) oe) (setq cc (nth 1 (nth oe edl))))
                 ((= (rem (1+ oe) n) of) (setq cc (nth 1 (nth of edl)))))
           (if cc
             (setq splits (ed:addsplit splits (nth 2 (nth i edl)) cc "width change at a bend: corner to corner" pts)
                   c2c (cons (nth 2 (nth i edl)) (cons cc c2c)))
             (if (setq h (ed:ray (nth 2 (nth i edl)) (nth 6 (nth i edl)) 0.01 edl))
               (setq sq (cons (list (nth 2 (nth i edl)) (caddr h)) sq))))))
       (setq i (1+ i)))
     (foreach s (reverse sq)
       (if (vl-some '(lambda (c) (< (distance c (car s)) 0.01)) c2c)
         (setq notes (append notes (list "Width change at a bend: a square-across line dropped, its corner already has a corner-to-corner line (no sliver) (B36)")))
         (setq splits (ed:addsplit splits (car s) (cadr s) "width change at a bend: square across" pts))))

     ;; ---- short road from the pad to an existing road (B27) ----
     ;; Four edges, all with partners: the shape alone has no road end. If an edge lies along the pad
     ;; (Prop-WS), it and the edge across from it are the two ends (pad and existing road).
     ;; Width = the end's length, length = the gap between the ends (25220: 25 x 15, 26184: 20 x 10).
     (setq stub nil stubwd nil)
     (if (and (null runs) (= n 4))
       (foreach e edl
         (if (and (not stub) (ed:pr edl (car e)) (ed:along (nth 1 e) (nth 2 e) "Prop-WS"))
           (setq stub e))))
     (if stub
       (setq o (nth (car (car (ed:pr edl (car stub)))) edl)
             splits nil
             labs (mapcar '(lambda (e) (if (or (= (car e) (car stub)) (= (car e) (car o))) "end" "side")) edl)
             stubwd (rtos (/ (nth 3 stub) csf) 2 2)
             notes (append notes (list (strcat "Short road: edge " (itoa (1+ (car stub))) " lies along the pad (Prop-WS), so edges "
                                               (itoa (1+ (car stub))) " and " (itoa (1+ (car o))) " are the road ends (B27)")))))

     ;; ---- generated centreline ----
     (if stub
       (setq gcl (list (ed:mid (nth 1 stub) (nth 2 stub)) (ed:mid (nth 1 o) (nth 2 o)))
             gxl (list (list (nth 1 stub) (nth 2 stub)) (list (nth 1 o) (nth 2 o))))
       (setq gcl (ed:gencl edl runs labs splits n csf ncuts) gxl (cadr gcl) notes (append notes (caddr gcl)) gcl (car gcl)))

     ;; ---- 3. cut the outline into pieces ----
     ;; add the split points to the outline
     (foreach e edl
       (setq aug (append aug (list (nth 1 e))) orig (append orig (list (car e))) on nil)
       (foreach s splits
         (foreach pA (list (car s) (cadr s))
           (setq tt (ed:dot (nth 4 e) (ed:sub pA (nth 1 e))))
           (if (and (> tt 0.01) (< tt (- (nth 3 e) 0.01))
                    (< (abs (ed:crs (nth 4 e) (ed:sub pA (nth 1 e)))) 0.01)
                    (not (vl-some '(lambda (y) (< (abs (- (car y) tt)) 0.01)) on)))
             (setq on (cons (list tt pA) on)))))
       (foreach y (vl-sort on '(lambda (y1 y2) (< (car y1) (car y2))))
         (setq aug (append aug (list (cadr y))) orig (append orig (list (car e))))))
     (setq m (length aug) pieces (list (ed:range m)))
     (foreach s splits
       (setq a (ed:vid (car s) aug) b (ed:vid (cadr s) aug) k nil i 0)
       (foreach pc pieces (if (and (not k) (member a pc) (member b pc)) (setq k i)) (setq i (1+ i)))
       (cond
         ((or (< a 0) (< b 0)) (setq notes (append notes (list "CHECK: a split line does not land on the outline"))))
         ((null k) (setq notes (append notes (list "CHECK: a split line crosses another one"))))
         (T
          (setq pc (nth k pieces) ia (vl-position a pc) ib (vl-position b pc)
                s1 (ed:seg pc ia ib) s2 (ed:seg pc ib ia))
          (if (and (> (length s1) 2) (> (length s2) 2))
            (setq pieces (append (ed:take pieces k) (list s1 s2) (ed:drop pieces (1+ k))))))))

     ;; ---- draw ----
     (setq doc (vla-get-ActiveDocument (vlax-get-acad-object)))
     (vla-StartUndoMark doc)
     (ed:layer "AI Test Edges" 6)
     (ed:layer "AI Test Pieces" 3)
     ;; yellow width lines and edge numbers
     (foreach e edl
       (setq pA (list (/ (+ (car (nth 1 e)) (car (nth 2 e))) 2.0) (/ (+ (cadr (nth 1 e)) (cadr (nth 2 e))) 2.0)))
       (if (ed:pr edl (car e))
         (progn
           (setq o (nth (car (car (ed:pr edl (car e)))) edl)
                 tt (ed:dot (nth 4 o) (ed:sub pA (nth 1 o)))
                 qB (list (+ (car (nth 1 o)) (* tt (car (nth 4 o)))) (+ (cadr (nth 1 o)) (* tt (cadr (nth 4 o))))))
           (ed:line pA qB 2)
           (ed:text (list (/ (+ (car pA) (car qB)) 2.0) (/ (+ (cadr pA) (cadr qB)) 2.0))
                    (rtos (/ (ed:gap edl (car e)) csf) 2 2) 1.5 2 "AI Test Edges")))
       (setq col (cdr (assoc (nth (car e) labs) '(("side" . 6) ("cut corner" . 4) ("end" . 3) ("step" . 5) ("variable" . 7)))))
       (ed:text (list (+ (car pA) (* 3.0 (car (nth 6 e)))) (+ (cadr pA) (* 3.0 (cadr (nth 6 e)))))
                (itoa (1+ (car e))) 2.0 col "AI Test Edges"))
     ;; cut corner labels, outside the outline along the cut: "10x10 Cut Corner" (ground metres)
     (ed:layer "AI Test Labels" 4)
     ;; A cut corner drawn as two lines (end cut corner that sticks out, 26095): one label, on the line
     ;; whose legs are whole 5 m sizes.
     (foreach e edl
       (setq lg (ed:legs edl (car e) (rem (+ (car e) n -1) n) (rem (1+ (car e)) n)))
       (if (and (= (nth (car e) labs) "cut corner")
                (or (not (or (= (nth (rem (+ (car e) n -1) n) labs) "cut corner") (= (nth (rem (1+ (car e)) n) labs) "cut corner")))
                    (and lg (ed:round5 (/ (car lg) csf)) (ed:round5 (/ (cadr lg) csf)))))
         (progn
           (setq pA (list (/ (+ (car (nth 1 e)) (car (nth 2 e))) 2.0) (/ (+ (cadr (nth 1 e)) (cadr (nth 2 e))) 2.0))
                 pA (list (- (car pA) (* 3.0 (car (nth 6 e)))) (- (cadr pA) (* 3.0 (cadr (nth 6 e))))))
           (if (setq x (cdr (assoc (car e) cutsz)))              ; size found by the rule (also where the road narrows without turning)
             (setq lg (list (atof x) (atof (substr x (+ 4 (vl-string-search " x " x)))))))
           (ed:textr pA (if lg (strcat (ed:num (/ (max (car lg) (cadr lg)) csf)) "x" (ed:num (/ (min (car lg) (cadr lg)) csf)) " Cut Corner") "Cut Corner")
                     2.0 4 "AI Test Labels" (angle (nth 1 e) (nth 2 e))))))
     ;; the lines across the road the centreline goes through the middle of (grey);
     ;; the centreline itself is drawn per piece below
     (ed:layer "AI Test Centreline" 7)
     (foreach x gxl (entmake (list '(0 . "LINE") '(8 . "AI Test Centreline") (cons 10 (car x)) (cons 11 (cadr x)) '(62 . 8))))
     ;; pieces
     (setq cls (ed:clsegs) clarcs (cadr cls) cls (car cls))
     (setq i 0 cols nil)
     (foreach pc pieces
       (setq i (1+ i) pl (mapcar '(lambda (y) (nth y aug)) pc)
             wd (if stubwd stubwd (ed:classify pc aug orig labs csf)) a (ed:area pl))
       (if (= wd "Variable")
         (setq col 1)
         (progn
           (if (not (assoc wd cols))
             (setq cols (append cols (list (cons wd (nth (min (length cols) 4) '(3 5 30 4 6)))))))
           (setq col (cdr (assoc wd cols)))))
       (ed:pline pl col "AI Test Pieces")
       (setq pA (ed:centre pl))
       (ed:text pA (strcat "P" (itoa i) "  " wd) 3.0 col "AI Test Pieces")
       (ed:text (list (car pA) (- (cadr pA) 4.0)) (strcat (rtos (/ a 10000.0 csf csf) 2 4) " ha") 2.5 col "AI Test Pieces")
       ;; length: the generated centreline inside this piece (ground m); dl = the drafter's, if drawn
       (setq dl (/ (apply '+ (mapcar '(lambda (s) (ed:clipLen (car s) (cadr s) pl)) cls)) csf)
             len (/ (ed:plLen gcl pl) csf))
       ;; the centreline cut at this piece's split lines, in the piece's colour, with its length
       (foreach y (ed:clipParts gcl pl)
         (ed:opl y col "AI Test Centreline")
         (ed:partLabel y (strcat "P" (itoa i) "  " (rtos (/ (ed:plLen y pl) csf) 2 2) " m") col))
       (setq res (append res (list (list i wd a len dl))))
       ;; one row per width; widths within 0.1 m are the same row (B33)
       (setq x (vl-some '(lambda (r) (if (and (/= wd "Variable") (/= (car r) "Variable")
                                             (<= (abs (- (distof wd) (distof (car r)))) 0.1)) r)) rows))
       (if (and (not x) (= wd "Variable")) (setq x (assoc wd rows)))
       (if x
         (setq rows (subst (list (car x) (+ a (cadr x)) (+ len (caddr x))) x rows))
         (setq rows (append rows (list (list wd a len))))))
     (if *ED-GEOM* (ed:geom pieces aug res cls csf gcl))
     (vla-EndUndoMark doc)

     ;; ---- report ----
     (setq lines (list
       (strcat "EDGES - " (getvar "DWGNAME") "   scale factor (CSF) used: " (rtos csf 2 6))
       (strcat "Edges: " (itoa n) (if (> arcs 0) (strcat "   (" (itoa arcs) " arcs, each followed in short straight pieces)") "")
               (if (> rep 0) (strcat "   (" (itoa rep) " repeated points skipped)") ""))
       ""
       (strcat (ed:pad "Edge" 6) (ed:pad "Length" 10) (ed:pad "Direction" 15) (ed:pad "Bend" 10)
               (ed:pad "Partner" 9) (ed:pad "Width" 9) "Label")
       (strcat (ed:pad "----" 6) (ed:pad "------" 10) (ed:pad "---------" 15) (ed:pad "----" 10)
               (ed:pad "-------" 9) (ed:pad "-----" 9) "-----")))
     (foreach e edl
       (setq pv (nth (rem (+ (car e) n -1) n) edl))
       (setq lines (append lines (list
         (strcat (ed:pad (itoa (1+ (car e))) 6)
                 (ed:pad (rtos (/ (nth 3 e) csf) 2 2) 10)
                 (ed:pad (angtos (angle (nth 1 e) (nth 2 e))) 15)
                 (ed:pad (strcat (rtos (ed:adiff (nth 5 pv) (nth 5 e)) 2 1) " deg") 10)
                 (ed:pad (if (nth 7 e) (itoa (1+ (car (car (nth 7 e))))) "-") 9)
                 (ed:pad (if (nth 7 e) (rtos (/ (ed:gap edl (car e)) csf) 2 2) "-") 9)
                 (nth (car e) labs)
                 (if (assoc (car e) cutsz) (strcat " (" (cdr (assoc (car e) cutsz)) ")") ""))))))

     (setq lines (append lines (list "" "Split lines:")))
     (if (null splits) (setq lines (append lines (list "  none (one piece)"))))
     (foreach s splits
       (setq lines (append lines (list (strcat "  " (ed:pad (rtos (/ (distance (car s) (cadr s)) csf) 2 2) 9) "m  " (caddr s))))))

     (setq lines (append lines (list "" "Pieces (layer \"AI Test Pieces\"):")))
     (foreach x res
       (setq lines (append lines (list (strcat "  P" (ed:pad (itoa (car x)) 5) (ed:pad (cadr x) 11)
                                                (ed:pad (strcat (rtos (/ (caddr x) 10000.0 csf csf) 2 4) " ha") 13)
                                                (ed:pad (strcat (rtos (cadddr x) 2 2) " m centreline") 22)
                                                (if cls (strcat "(drafter's: " (rtos (nth 4 x) 2 2) " m)") ""))))))

     ;; like AREAINFO (B4): ha to 0.001, acres = ha x 2.4710538 to 0.01, length rounded up to the metre
     (setq lines (append lines (list "" "AREA REQUIRED (access road only)      Hectares    Acres  Length")))
     (setq tH 0.0 tA 0.0 tL 0)
     (foreach x (vl-sort rows '(lambda (y1 y2) (cond ((= (car y1) "Variable") nil) ((= (car y2) "Variable") T)
                                                       (T (< (distof (car y1)) (distof (car y2)))))))
       (setq hh (/ (cadr x) 10000.0 csf csf)
             aa (/ (fix (+ (* hh 2.4710538146717 100.0) 0.5)) 100.0)
             ll (fix (+ (caddr x) 0.999999))
             tH (+ tH hh) tA (+ tA aa) tL (+ tL ll))
       (setq lines (append lines (list (strcat "  " (ed:pad (if (= (car x) "Variable") "Variable Width Access Road"
                                                                (strcat (car x) " Access Road")) 34)
                                                (ed:pad (rtos hh 2 3) 12) (ed:pad (rtos aa 2 2) 9) (itoa ll))))))
     (setq lines (append lines (list (strcat "  " (ed:pad "Total" 34) (ed:pad (rtos tH 2 3) 12) (ed:pad (rtos tA 2 2) 9) (itoa tL)))))
     (setq lines (append lines (list "  Length = the generated centreline (layer \"AI Test Centreline\"), not the drafter's.")))
     (if (> clarcs 0)
       (setq notes (append notes (list (strcat (itoa clarcs) " arc(s) in the centreline: measured as straight lines for now.")))))
     (setq a (apply '+ (mapcar 'caddr res)) b (ed:area pts))
     (setq lines (append lines (list ""
       (strcat "Self-check: pieces add up to " (rtos (/ a 10000.0 csf csf) 2 4) " ha, outline is "
               (rtos (/ b 10000.0 csf csf) 2 4) " ha  -> " (if (< (abs (- a b)) 0.5) "OK" "CHECK: they do not match")))))
     (if notes (setq lines (append lines (list "" "Notes:") (mapcar '(lambda (y) (strcat "  " y)) notes))))

     (setq lines (append lines (list
       ""
       "What the columns mean:"
       "  Length    = how long the edge is (ground metres)"
       "  Direction = which way the edge points, shown the same way DIST shows it"
       "  Bend      = how much it turns from the edge before it (0 deg = straight on)"
       "  Partner   = the nearest edge on the other side of the road running side by side with it"
       "  Width     = straight-across distance to the partner (ground metres)"
       "  Label     = side / cut corner / end / step / variable (see the top of inv-edges.lsp)"
       ""
       "Edge numbers: magenta side, cyan cut corner, green end, blue step, white variable. Yellow lines = width."
       "Pieces: one colour per width, red = Variable. Test layers do not plot. UNDO once removes it all.")))

     (foreach s lines (princ (strcat "\n" s)))
     (setq dir (strcat (getenv "USERPROFILE") "\\Documents\\AreaInfo"))
     (vl-mkdir dir)
     (setq fn (strcat dir "\\" (vl-filename-base (getvar "DWGNAME")) " - EDGES.txt"))
     (if (setq fh (open fn "w"))
       (progn (foreach s lines (write-line s fh)) (close fh) (startapp "notepad" fn)))))
  (princ))

(princ "\nEDGES loaded. Type EDGES and pick the Prop-AR outline.")
(princ)
