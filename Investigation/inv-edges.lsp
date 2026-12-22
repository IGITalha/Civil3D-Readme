;;; EDGES - investigation only (does not change the polyline)
;;; Pick a closed polyline (the Prop-AR outline). It:
;;;   1. finds each edge's partner across the road and the width (yellow lines)
;;;   2. gives every edge a label (number colour in the drawing):
;;;        side       (magenta) has a partner across the road
;;;        cut corner (cyan)    at a bend: one edge pointing exactly halfway between its neighbours
;;;                             at an end: the side carried straight on lands on a corner of the end;
;;;                             the edges outside that line are the cut corner
;;;        end        (green)   a run of edges with no partner where the road turns round
;;;                             (the edge before the run and the edge after it are partners)
;;;        step       (blue)    a run square across the road (80 deg or more) between two widths:
;;;                             the width jumps with no length along the road, so no piece of its own
;;;        variable   (white)   any other run of edges with no partner (the width is changing)
;;;   3. draws split lines and the width pieces (layer "AI Test Pieces"):
;;;        width change in the middle  -> square across at both ends of the run (snaps to a corner
;;;                                       within 0.5 m; if it lands within half the width of a corner
;;;                                       where the other side changes width, corner to corner)
;;;        width change at a bend      -> corner to corner (only if the two edges share no width:
;;;                                       a long edge can be across from both a 20 and a 30)
;;;        end with an edge under 25 deg to the road that runs along it farther than the road is wide
;;;                                    -> the road narrows there; that bit is Variable. Cut: corner to
;;;                                       corner if within 1.5 x width, else the end edge carried across,
;;;                                       else square across from the last full-width corner
;;;        end edges all cutting across (25 deg or more) -> just the end, no split
;;;        each piece: sides running together at one width -> that width, otherwise Variable
;;;   4. lists everything, with the pieces added up like the Area Required table and a self-check
;;; Layers "AI Test Edges" and "AI Test Pieces" do not plot. One UNDO removes it all.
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

(defun ed:partners (e edl / o ta tb ov gap out)                ; edges on the other side running side by side
  (foreach o edl
    (if (and (/= (car o) (car e)) (< (ed:adiff (nth 5 e) (+ (nth 5 o) 180.0)) 0.5))   ; points the opposite way
      (progn
        (setq ta (ed:dot (nth 4 e) (ed:sub (nth 1 o) (nth 1 e)))
              tb (ed:dot (nth 4 e) (ed:sub (nth 2 o) (nth 1 e)))
              ov (- (min (nth 3 e) (max ta tb)) (max 0.0 (min ta tb)))            ; how much they sit side by side
              gap (abs (ed:crs (nth 4 e) (ed:sub (nth 1 o) (nth 1 e)))))           ; straight across
        (if (and (> ov 1.0) (>= gap 2.0) (<= gap 60.0)) (setq out (cons (list (car o) gap) out))))))
  (vl-sort out '(lambda (x y) (< (cadr x) (cadr y)))))

(defun ed:toroad (edl k r / x)                                 ; angle between edge k and road edge r, 0..90
  (setq x (ed:adiff (nth 5 (nth k edl)) (nth 5 (nth r edl))))
  (if (> x 90.0) (- 180.0 x) x))

(defun ed:samew (edl i j csf)                                  ; do edges i and j share a width (any partner, within 0.05)?
  (vl-some '(lambda (x) (vl-some '(lambda (y) (<= (abs (- (/ (cadr x) csf) (/ (cadr y) csf))) 0.05)) (ed:pr edl j)))
           (ed:pr edl i)))

(defun ed:pr (edl i) (nth 7 (nth i edl)))                      ; partners of edge i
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
                gap (abs (ed:crs (nth 3 e) (ed:sub (car o) (car e)))))
          (if (and (> ov 1.0) (>= gap 2.0) (<= gap 60.0) (or (null g) (< gap g))) (setq g gap)))))
    (cond (g (setq ws (cons (/ g csf) ws)))
          ((not (member (nth (nth 5 e) labs) '("cut corner" "end" "step"))) (setq bad T))))
  (if (and (not bad) ws (vl-every '(lambda (x) (<= (abs (- x (car ws))) 0.05)) ws))
    (rtos (/ (apply '+ ws) (length ws)) 2 2)
    "Variable"))

;; ---------- the command ----------
(defun c:EDGES ( / sel ed raw pts arcs n i j k p q e o csf sgn edl doc labs p0 gs ge runs r len ids
                   eb ea pv nx off isend be ae hit cut endi pA qB w h1 h2 splits notes f oe of cc h
                   aug orig on tt m pieces a b pc ia ib s1 s2 res pl wd cols col rows lines dir fn fh x g chg used h3 h4)
  (setq sel (entsel "\nPick the Prop-AR outline (polyline): "))
  (cond
    ((null sel) (princ "\nNothing picked."))
    ((/= (cdr (assoc 0 (setq ed (entget (car sel))))) "LWPOLYLINE")
     (princ "\nThat is not a polyline."))
    (T
     ;; corners of the polyline, without repeated points
     (setq raw '() arcs 0)
     (foreach g ed
       (cond ((= (car g) 10) (setq raw (cons (list (cadr g) (caddr g)) raw)))
             ((and (= (car g) 42) (/= (cdr g) 0.0)) (setq arcs (1+ arcs)))))
     (setq raw (reverse raw) pts '() i 0)
     (while (< i (length raw))
       (if (> (distance (nth i raw) (nth (rem (1+ i) (length raw)) raw)) 0.001)
         (setq pts (cons (nth i raw) pts)))
       (setq i (1+ i)))
     (setq pts (reverse pts) n (length pts))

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
       (if (and (ed:pr edl i) (ed:pr edl f) (not (ed:samew edl i f csf)))
         (setq chg (cons (nth 2 (nth i edl)) chg)))
       (setq i (1+ i)))

     (foreach r runs
       (setq gs (car r) ge (cadr r) eb (caddr r) ea (cadddr r)
             len (1+ (rem (+ (- ge gs) n) n)) ids '() k 0)
       (while (< k len) (setq ids (append ids (list (rem (+ gs k) n))) k (1+ k)))
       (setq isend (cond ((ed:isPr edl eb ea)) ((ed:isPr edl ea eb))))   ; (partner gap) or nil
       (setq pv (nth eb edl) nx (nth ea edl)
             off (ed:adiff (nth 5 (nth gs edl)) (+ (nth 5 pv) (/ (ed:sdiff (nth 5 pv) (nth 5 nx)) 2.0))))
       (cond
         ;; cut corner at a bend: one edge, exactly halfway between its neighbours
         ((and (= len 1) (< off 1.0) (not isend))
          (setq labs (ed:setn labs gs "cut corner")))
         ;; road end
         (isend
          (cond
            ((= len 1) (setq labs (ed:setn labs gs "end")))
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
                   ((<= (distance pA qB) (* 1.5 w))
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
          (foreach x (list (list (nth 2 (nth eb edl)) (nth eb edl)) (list (nth 1 (nth ea edl)) (nth ea edl)))
            (if (setq h (ed:ray (car x) (nth 6 (cadr x)) 0.01 edl))
              (progn
                ;; the other side changes width near where the line lands: go corner to corner
                (setq cc nil w (* 0.5 (car h)))
                (foreach y chg
                  (if (and (not (equal y (car x) 0.01)) (<= (distance y (caddr h)) w))
                    (setq cc y w (distance y (caddr h)))))
                (if cc
                  (setq splits (ed:addsplit splits (car x) cc "width change: corner to corner (the other side changes width here)" pts)
                        used (cons cc used))
                  (setq splits (ed:addsplit splits (car x) (caddr h) "width change: square across" pts))))
              (setq notes (append notes (list (strcat "CHECK: nothing straight across from edge " (itoa (1+ (car (cadr x)))))))))))))

     ;; width change at a bend between two edges that both have partners: corner to corner
     (setq i 0)
     (while (< i n)
       (setq f (rem (1+ i) n))
       (if (and (ed:pr edl i) (ed:pr edl f)
                (not (ed:samew edl i f csf))                   ; no width in common: the width changes here
                (not (member (nth 2 (nth i edl)) used)))       ; not already joined to a Variable run
         (progn
           (setq oe (car (car (ed:pr edl i))) of (car (car (ed:pr edl f))) cc nil)
           (cond ((= (rem (1+ of) n) oe) (setq cc (nth 1 (nth oe edl))))
                 ((= (rem (1+ oe) n) of) (setq cc (nth 1 (nth of edl)))))
           (if cc
             (setq splits (ed:addsplit splits (nth 2 (nth i edl)) cc "width change at a bend: corner to corner" pts))
             (if (setq h (ed:ray (nth 2 (nth i edl)) (nth 6 (nth i edl)) 0.01 edl))
               (setq splits (ed:addsplit splits (nth 2 (nth i edl)) (caddr h) "width change at a bend: square across" pts))))))
       (setq i (1+ i)))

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
     ;; pieces
     (setq i 0 cols nil)
     (foreach pc pieces
       (setq i (1+ i) pl (mapcar '(lambda (y) (nth y aug)) pc)
             wd (ed:classify pc aug orig labs csf) a (ed:area pl))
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
       (setq res (append res (list (list i wd a))))
       (if (assoc wd rows)
         (setq rows (subst (cons wd (+ a (cdr (assoc wd rows)))) (assoc wd rows) rows))
         (setq rows (append rows (list (cons wd a))))))
     (vla-EndUndoMark doc)

     ;; ---- report ----
     (setq lines (list
       (strcat "EDGES - " (getvar "DWGNAME") "   scale factor (CSF) used: " (rtos csf 2 6))
       (strcat "Edges: " (itoa n) (if (> arcs 0) (strcat "   (" (itoa arcs) " arc edges: treated as straight for now)") "")
               (if (/= n (length raw)) (strcat "   (" (itoa (- (length raw) n)) " repeated points skipped)") ""))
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
                 (nth (car e) labs))))))

     (setq lines (append lines (list "" "Split lines:")))
     (if (null splits) (setq lines (append lines (list "  none (one piece)"))))
     (foreach s splits
       (setq lines (append lines (list (strcat "  " (ed:pad (rtos (/ (distance (car s) (cadr s)) csf) 2 2) 9) "m  " (caddr s))))))

     (setq lines (append lines (list "" "Pieces (layer \"AI Test Pieces\"):")))
     (foreach x res
       (setq lines (append lines (list (strcat "  P" (ed:pad (itoa (car x)) 5) (ed:pad (cadr x) 11)
                                                (rtos (/ (caddr x) 10000.0 csf csf) 2 4) " ha")))))

     (setq lines (append lines (list "" "Added up like the Area Required table:")))
     (foreach x (vl-sort rows '(lambda (y1 y2) (cond ((= (car y1) "Variable") nil) ((= (car y2) "Variable") T)
                                                       (T (< (distof (car y1)) (distof (car y2)))))))
       (setq lines (append lines (list (strcat "  " (ed:pad (if (= (car x) "Variable") "Variable Width Access Road"
                                                                (strcat (car x) " Access Road")) 30)
                                                (rtos (/ (cdr x) 10000.0 csf csf) 2 3) " ha")))))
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
