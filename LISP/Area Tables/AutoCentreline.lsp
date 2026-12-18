;;; AutoCentreline.lsp - AUTOCL: draw a road centreline from the road outline (TEST, step 1, 2026-12-17)
;;;
;;; Step 1 = straight roads, constant width only (see Worklog/2026-12-17.md):
;;;   - pick the road outline (closed polyline on Prop-AR, straight edges only)
;;;   - every pair of parallel edges facing each other (2-40 m apart) = a stretch of constant width
;;;   - centreline = the line halfway between them; at a bend the halfway lines meet (the bend point)
;;;   - it starts and stops where the halfway line leaves the road (the end edges: pad / main road)
;;;   - where BOTH edges change between two stretches (variable width, odd shapes) it stops and says so:
;;;     step 1 does not measure those parts
;;; It draws its centreline on a new non-plotting layer "AI Test Centreline" (magenta), next to the
;;; drafter's, and compares the two. Nothing else in the drawing changes. One U removes what it drew.
;;; Output saved in Documents\AreaInfo\<drawing> - AUTOCL.txt (opens in Notepad).
;;; Load: APPLOAD this file, then type AUTOCL.

(vl-load-com)

(setq acl:Layer "AI Test Centreline"
      acl:CLLayer "Areas Linework-Text and Centreline")

;;; ---------- small helpers ----------
(defun acl:v- (a b) (list (- (car a) (car b)) (- (cadr a) (cadr b))))
(defun acl:v+ (a b) (list (+ (car a) (car b)) (+ (cadr a) (cadr b))))
(defun acl:v* (a k) (list (* (car a) k) (* (cadr a) k)))
(defun acl:dot (a b) (+ (* (car a) (car b)) (* (cadr a) (cadr b))))
(defun acl:crs (a b) (- (* (car a) (cadr b)) (* (cadr a) (car b))))
(defun acl:unit (a / l) (setq l (sqrt (acl:dot a a))) (if (> l 1e-9) (acl:v* a (/ 1.0 l)) (list 0.0 0.0)))
(defun acl:fmt (x dp / z s) (setq z (getvar "DIMZIN")) (setvar "DIMZIN" 0) (setq s (rtos x 2 dp)) (setvar "DIMZIN" z) s)
(defun acl:xy (p) (strcat (acl:fmt (car p) 1) "," (acl:fmt (cadr p) 1)))
(defun acl:out (s) (setq acl:buf (cons s acl:buf)) (princ (strcat "\n" s)))
(defun acl:note (s) (setq acl:notes (cons s acl:notes)))
(defun acl:cd (x y n / k) (setq k (abs (- x y))) (min k (- n k)))      ; steps between two edges around the outline

(defun acl:inside (pts p / in j b)                                       ; ray casting
  (setq in nil j (last pts))
  (foreach a pts
    (setq b j)
    (if (and (/= (> (cadr a) (cadr p)) (> (cadr b) (cadr p)))
             (< (car p) (+ (car a) (/ (* (- (car b) (car a)) (- (cadr p) (cadr a))) (- (cadr b) (cadr a))))))
      (setq in (not in)))
    (setq j a))
  in
)

;;; drop repeated points and points in the middle of a straight edge (less than 0.2 degrees of turn)
(defun acl:clean (pts / changed n i out a b c)
  (setq changed T)
  (while (and changed (> (length pts) 3))
    (setq changed nil n (length pts) i 0 out nil)
    (while (< i n)
      (setq a (nth (rem (+ i n -1) n) pts) b (nth i pts) c (nth (rem (1+ i) n) pts))
      (if (or (< (distance a b) 0.01)
              (and (< (abs (acl:crs (acl:unit (acl:v- b a)) (acl:unit (acl:v- c b)))) 0.0035)
                   (> (acl:dot (acl:v- b a) (acl:v- c b)) 0.0)))
        (setq changed T)
        (setq out (cons b out)))
      (setq i (1+ i)))
    (setq pts (reverse out)))
  pts
)

;;; edges: (index start end direction length inward-normal); the outline is made anticlockwise first
(defun acl:edges (pts / s n i p q u res)
  (setq s 0.0 n (length pts) i 0)
  (repeat n (setq p (nth i pts) q (nth (rem (1+ i) n) pts) s (+ s (acl:crs p q)) i (1+ i)))
  (if (< s 0.0) (setq pts (reverse pts)))
  (setq acl:pts pts i 0)
  (repeat n
    (setq p (nth i pts) q (nth (rem (1+ i) n) pts) u (acl:unit (acl:v- q p)))
    (setq res (cons (list i p q u (distance p q) (list (- (cadr u)) (car u))) res) i (1+ i)))
  (reverse res)
)

;;; how edge eb sits against edge ea: (width lo hi) or nil. Parallel (within ~0.1 degree), facing, 2-40 m apart,
;;; overlapping more than 1 m, and the space between them is inside the road
(defun acl:facing (ea eb / d1 d2 d t1 t2 lo hi)
  (if (< (acl:dot (nth 3 ea) (nth 3 eb)) -0.999998)
    (progn
      (setq d1 (acl:dot (acl:v- (nth 1 eb) (nth 1 ea)) (nth 5 ea))
            d2 (acl:dot (acl:v- (nth 2 eb) (nth 1 ea)) (nth 5 ea))
            d  (/ (+ d1 d2) 2.0)
            t1 (acl:dot (acl:v- (nth 1 eb) (nth 1 ea)) (nth 3 ea))
            t2 (acl:dot (acl:v- (nth 2 eb) (nth 1 ea)) (nth 3 ea))
            lo (max 0.0 (min t1 t2))
            hi (min (nth 4 ea) (max t1 t2)))
      (if (and (> d 2.0) (< d 40.0) (> (- hi lo) 1.0)
               (acl:inside acl:pts (acl:v+ (nth 1 ea) (acl:v+ (acl:v* (nth 3 ea) (/ (+ lo hi) 2.0)) (acl:v* (nth 5 ea) (/ d 2.0))))))
        (list d lo hi)))))

;;; pairs of parallel edges: each edge with its nearest facing edge, both ways, no repeats
(defun acl:pairs (edl / res best f k)
  (foreach ea edl
    (setq best nil)
    (foreach eb edl
      (if (and (/= (car ea) (car eb)) (setq f (acl:facing ea eb)) (or (null best) (< (car f) (cadr best))))
        (setq best (list (car eb) (car f)))))
    (if best
      (progn
        (setq k (list (min (car ea) (car best)) (max (car ea) (car best))))
        (if (not (member k res)) (setq res (cons k res))))))
  (reverse res)
)

;;; a stretch: (edgeA edgeB width origin direction lo hi); its halfway line is origin + direction * t, t from lo to hi
(defun acl:stretch (edl k / ea f)
  (setq ea (nth (car k) edl) f (acl:facing ea (nth (cadr k) edl)))
  (list (car k) (cadr k) (car f) (acl:v+ (nth 1 ea) (acl:v* (nth 5 ea) (/ (car f) 2.0))) (nth 3 ea) (cadr f) (caddr f))
)
(defun acl:pt (g tt) (acl:v+ (nth 3 g) (acl:v* (nth 4 g) tt)))
(defun acl:ctr (g) (acl:pt g (/ (+ (nth 5 g) (nth 6 g)) 2.0)))
(defun acl:far (g dir / e1 e2)                                           ; end of the parallel part, along dir
  (setq e1 (acl:pt g (nth 5 g)) e2 (acl:pt g (nth 6 g)))
  (if (> (acl:dot e1 dir) (acl:dot e2 dir)) e1 e2))

;;; steps around the outline between the matching edges of two stretches: (sideA sideB)
(defun acl:match (P Q n / s1 s2)
  (setq s1 (list (acl:cd (car P) (car Q) n) (acl:cd (cadr P) (cadr Q) n))
        s2 (list (acl:cd (car P) (cadr Q) n) (acl:cd (cadr P) (car Q) n)))
  (if (<= (apply '+ s1) (apply '+ s2)) s1 s2))

;;; edges strictly between edges x and y, the short way round the outline
(defun acl:between (x y n / k d i res)
  (setq k (acl:cd x y n) d (if (= (rem (+ x k) n) y) 1 -1) i 1)
  (while (< i k) (setq res (cons (rem (+ x (* d i) n n) n) res) i (1+ i)))
  res)
;;; neighbours: at most 3 steps apart on both sides, and no edge of another stretch in between
;;; (2026-12-17, 26095: on a 13-edge outline, stretches 1 and 3 looked like neighbours)
(defun acl:nbr-p (P Q n used / a b c d)
  (setq a (car P) b (cadr P))
  (if (<= (+ (acl:cd a (car Q) n) (acl:cd b (cadr Q) n)) (+ (acl:cd a (cadr Q) n) (acl:cd b (car Q) n)))
    (setq c (car Q) d (cadr Q))
    (setq c (cadr Q) d (car Q)))
  (and (<= (acl:cd a c n) 3) (<= (acl:cd b d n) 3)
       (not (vl-some '(lambda (i) (member i used)) (append (acl:between a c n) (acl:between b d n))))))

;;; first outline edge hit by a ray from c along dir (skipping edges in skip): (point edge-index) or nil
(defun acl:hit (c dir edl skip / best p r den s t0)
  (foreach e edl
    (if (not (member (car e) skip))
      (progn
        (setq p (nth 1 e) r (acl:v- (nth 2 e) p) den (acl:crs dir r))
        (if (> (abs den) 1e-9)
          (progn
            (setq s (/ (acl:crs (acl:v- p c) r) den) t0 (/ (acl:crs (acl:v- p c) dir) den))
            (if (and (> s 1e-6) (>= t0 -1e-9) (<= t0 (+ 1.0 1e-9)) (or (null best) (< s (car best))))
              (setq best (list s (car e)))))))))
  (if best (list (acl:v+ c (acl:v* dir (car best))) (cadr best))))

;;; the road end beyond stretch g along dir: where the halfway line leaves the road through an end edge
;;; (an edge close to both of g's edges around the outline), else nil
(defun acl:end (g dir edl n / h)
  (setq h (acl:hit (acl:ctr g) dir edl (list (car g) (cadr g))))
  (if (and h (<= (acl:cd (cadr h) (car g) n) 3) (<= (acl:cd (cadr h) (cadr g) n) 3)) (car h)))

;;; direction of each stretch along the chain (towards the next one)
(defun acl:dirs (gs / m i g u res)
  (setq m (length gs) i 0)
  (foreach g gs
    (setq u (nth 4 g))
    (cond ((< i (1- m)) (if (< (acl:dot u (acl:v- (acl:ctr (nth (1+ i) gs)) (acl:ctr g))) 0.0) (setq u (acl:v* u -1.0))))
          ((> i 0) (if (< (acl:dot u (acl:v- (acl:ctr g) (acl:ctr (nth (1- i) gs)))) 0.0) (setq u (acl:v* u -1.0)))))
    (setq res (cons u res) i (1+ i)))
  (reverse res)
)

(defun acl:seg (p q w) (if (> (distance p q) 1e-6) (setq acl:segs (cons (list p q w) acl:segs))))

;;; one chain of stretches -> centreline runs (acl:runs) and pieces with their width (acl:segs)
(defun acl:doChain (gs edl n / ds m i P Q dP dQ mm sn off X run lp st en brk)
  (setq ds (acl:dirs gs) m (length gs) P (car gs) dP (car ds))
  (if (not (setq st (acl:end P (acl:v* dP -1.0) edl n)))
    (progn (setq st (acl:far P (acl:v* dP -1.0)))
           (acl:note (strcat "Start " (acl:xy st) ": no road end found here, starts where the parallel edges start."))))
  (setq run (list st) lp st i 0)
  (while (< i (1- m))
    (setq P (nth i gs) Q (nth (1+ i) gs) dP (nth i ds) dQ (nth (1+ i) ds)
          mm (acl:match P Q n) sn (acl:crs dP dQ) brk nil)
    (cond
      ((and (> (car mm) 1) (> (cadr mm) 1))
       (setq brk "both edges change here (variable width, or a shape step 1 doesn't handle)"))
      ((< (abs sn) 0.035)                                                   ; (almost) straight on
       (if (>= (setq off (abs (acl:crs dP (acl:v- (nth 3 Q) (nth 3 P))))) 0.3)
         (setq brk (strcat "the width changes on a straight (" (acl:fmt (/ (nth 2 P) acl:csf) 2) " to " (acl:fmt (/ (nth 2 Q) acl:csf) 2) ")"))))
      (T                                                                    ; a bend: the halfway lines meet
       (setq X (acl:v+ (nth 3 P) (acl:v* dP (/ (acl:crs (acl:v- (nth 3 Q) (nth 3 P)) dQ) sn))))
       (acl:seg lp X (nth 2 P))
       (setq run (cons X run) lp X)
       (if (> (abs (- (nth 2 P) (nth 2 Q))) 0.05)
         (acl:note (strcat "Bend " (acl:xy X) ": width changes " (acl:fmt (/ (nth 2 P) acl:csf) 2) " to " (acl:fmt (/ (nth 2 Q) acl:csf) 2) " (split here).")))
       (if (or (> (car mm) 1) (> (cadr mm) 1))
         (acl:note (strcat "Bend " (acl:xy X) ": extra edge(s) on one side (cut corner?), centreline goes through the bend point.")))))
    (if brk
      (progn
        (setq en (acl:far P dP))
        (acl:seg lp en (nth 2 P))
        (setq acl:runs (cons (reverse (cons en run)) acl:runs)
              st (acl:far Q (acl:v* dQ -1.0)))
        (acl:note (strcat "Gap from " (acl:xy en) " to " (acl:xy st) ": " brk ". Not measured in step 1."))
        (setq run (list st) lp st)))
    (setq i (1+ i)))
  (setq P (last gs) dP (last ds))
  (if (not (setq en (acl:end P dP edl n)))
    (progn (setq en (acl:far P dP))
           (acl:note (strcat "End " (acl:xy en) ": no road end found here, stops where the parallel edges stop."))))
  (acl:seg lp en (nth 2 P))
  (setq acl:runs (cons (reverse (cons en run)) acl:runs))
)

;;; how much of curve c lies within tol of the curves in others (sampled every metre): (metres max-distance)
(defun acl:near (c others tol / L d p dmin q hit mx)
  (setq L (vlax-curve-getDistAtParam c (vlax-curve-getEndParam c)) d 0.0 hit 0 mx 0.0)
  (while (<= d L)
    (setq p (vlax-curve-getPointAtDist c d) dmin nil)
    (foreach o others
      (if (setq q (vlax-curve-getClosestPointTo o p))
        (if (or (null dmin) (< (distance p q) dmin)) (setq dmin (distance p q)))))
    (if dmin (progn (if (< dmin tol) (setq hit (1+ hit))) (if (> dmin mx) (setq mx dmin))))
    (setq d (+ d 1.0)))
  (list (float hit) mx)
)

(defun acl:show (/ dir fn f)
  (setq dir (strcat (getenv "USERPROFILE") "\\Documents\\AreaInfo"))
  (vl-mkdir dir)
  (setq fn (strcat dir "\\" (vl-filename-base (getvar "DWGNAME")) " - AUTOCL.txt"))
  (if (setq f (open fn "w"))
    (progn (foreach l (reverse acl:buf) (write-line l f)) (close f)
           (startapp "notepad" (strcat "\"" fn "\"")) (princ (strcat "\nSaved: " fn)))))

;;; ---------- the command ----------
(defun c:AUTOCL (/ *error* doc sel ed pts edl prs sts nb n k j vis chains ch cur prev nx csf byW x ours dl r i P Q g e s o used)
  (defun *error* (m) (if acl:undo (progn (vla-EndUndoMark acl:undo) (setq acl:undo nil)))
    (if (not (wcmatch (strcase m) "*CANCEL*,*QUIT*")) (princ (strcat "\nAUTOCL: " m))) (princ))
  (setq acl:buf nil acl:notes nil acl:segs nil acl:runs nil acl:undo nil
        doc (vla-get-ActiveDocument (vlax-get-acad-object))
        csf (getvar "USERR1"))
  (if (<= csf 0.0) (setq csf 1.0))
  (setq acl:csf csf)                                                    ; widths shown on the ground (grid / CSF)
  (setq sel (entsel "\nPick the road outline (closed polyline on Prop-AR): "))
  (cond
    ((null sel) (princ "\nNothing picked."))
    ((not (and (= "LWPOLYLINE" (cdr (assoc 0 (setq ed (entget (car sel))))))
               (= 1 (logand 1 (cdr (assoc 70 ed))))))
     (princ "\nThat isn't a closed polyline."))
    ((vl-some '(lambda (x) (and (= 42 (car x)) (> (abs (cdr x)) 1e-6))) ed)
     (princ "\nThis outline has curves (arcs): step 1 handles straight edges only."))
    (T
     (if (/= (strcase (cdr (assoc 8 ed))) "PROP-AR")
       (acl:note (strcat "The outline is on \"" (cdr (assoc 8 ed)) "\", not Prop-AR (used anyway).")))
     (setq pts (acl:clean (mapcar '(lambda (x) (list (cadr x) (caddr x))) (vl-remove-if-not '(lambda (x) (= 10 (car x))) ed)))
           edl   (acl:edges pts)
           n   (length edl)
           prs (acl:pairs edl)
           sts   (mapcar '(lambda (k) (acl:stretch edl k)) prs))
     ;; neighbours: next to each other around the outline on both sides, nothing in between
     (setq nb nil k 0 x nil)
     (foreach k prs (setq x (append k x)))
     (setq used x k 0)
     (foreach P sts
       (setq x nil j 0)
       (foreach Q sts
         (if (and (/= k j) (acl:nbr-p P Q n used)) (setq x (cons j x)))
         (setq j (1+ j)))
       (setq nb (cons (reverse x) nb) k (1+ k)))
     (setq nb (reverse nb))
     ;; report what it found
     (acl:out "")
     (acl:out (strcat "AUTOCL (test, step 1: straight roads, constant width)   CSF " (acl:fmt csf 6)))
     (acl:out (strcat "Outline: " (itoa n) " edges after tidying. Parallel stretches found: " (itoa (length sts))))
     (setq k 0)
     (foreach g sts
       (setq k (1+ k))
       (acl:out (strcat "   " (itoa k) ". width " (acl:fmt (/ (nth 2 g) csf) 2) " m, parallel for " (acl:fmt (/ (- (nth 6 g) (nth 5 g)) csf) 1)
                        " m, around " (acl:xy (acl:ctr g)) "  (edges " (itoa (car g)) " & " (itoa (cadr g)) ")")))
     (setq x nil)
     (foreach e edl (if (not (vl-some '(lambda (k) (member (car e) k)) prs)) (setq x (cons e x))))
     (if x
       (progn (acl:out "   Edges with no parallel partner (ends, cut corners, tapers):")
              (foreach e (reverse x)
                (acl:out (strcat "      edge " (itoa (car e)) ": " (acl:fmt (nth 4 e) 1) " m at " (acl:xy (acl:v* (acl:v+ (nth 1 e) (nth 2 e)) 0.5)))))))
     (cond
       ((null sts) (acl:out "No parallel edges found: nothing drawn."))
       ((vl-some '(lambda (x) (> (length x) 2)) nb)
        (acl:out "The road branches, or the shape isn't understood (a stretch with more than 2 neighbours): nothing drawn."))
       (T
        ;; chains of neighbouring stretches, end to end
        (setq vis nil chains nil)
        (while (setq k (vl-some '(lambda (i) (if (and (not (member i vis)) (<= (length (nth i nb)) 1)) i))
                                (vl-sort (mapcar '(lambda (g) (vl-position g sts)) sts) '<)))
          (setq ch (list k) vis (cons k vis) prev nil cur k)
          (while (setq nx (vl-some '(lambda (i) (if (not (member i vis)) i)) (nth cur nb)))
            (setq ch (cons nx ch) vis (cons nx vis) prev cur cur nx))
          (setq chains (cons (mapcar '(lambda (i) (nth i sts)) (reverse ch)) chains)))
        (if (< (length vis) (length sts)) (acl:note "Some stretches form a loop: not drawn."))
        (foreach ch (reverse chains) (acl:doChain ch edl n))
        ;; draw on the test layer, inside one undo mark
        (vla-StartUndoMark doc) (setq acl:undo doc)
        (if (not (tblsearch "LAYER" acl:Layer))
          (entmake (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord")
                         (cons 2 acl:Layer) '(70 . 0) '(62 . 6) '(6 . "Continuous") '(290 . 0))))
        (setq ours nil)
        (foreach r (reverse acl:runs)
          (if (entmake (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 acl:Layer) '(100 . "AcDbPolyline")
                                     (cons 90 (length r)) '(70 . 0))
                               (mapcar '(lambda (p) (cons 10 p)) r)))
            (setq ours (cons (entlast) ours))))
        (setq ours (reverse ours))
        (vla-EndUndoMark doc) (setq acl:undo nil)
        ;; lengths by width (ground m)
        (acl:out "")
        (acl:out (strcat "OUR CENTRELINE (magenta, layer \"" acl:Layer "\"), ground m:"))
        (setq byW nil)
        (foreach s acl:segs
          (setq k (acl:fmt (/ (nth 2 s) csf) 2) x (assoc k byW))
          (setq byW (if x (subst (cons k (+ (cdr x) (/ (distance (car s) (cadr s)) csf))) x byW)
                          (cons (cons k (/ (distance (car s) (cadr s)) csf)) byW))))
        (foreach x (vl-sort byW '(lambda (a b) (< (car a) (car b))))
          (acl:out (strcat "   width " (car x) ": " (acl:fmt (cdr x) 2) " m  (rounded up " (itoa (fix (+ (cdr x) 0.999999))) ")")))
        ;; compare with the drafter's centreline
        (setq dl nil)
        (if (setq x (ssget "_X" (list '(0 . "LINE,LWPOLYLINE") (cons 8 acl:CLLayer) '(410 . "Model"))))
          (repeat (setq i (sslength x)) (setq dl (cons (ssname x (setq i (1- i))) dl))))
        (acl:out "")
        (acl:out (strcat "COMPARED WITH THE DRAFTER'S CENTRELINE (\"" acl:CLLayer "\"), within 0.5 m:"))
        (if (null dl)
          (acl:out "   no drafter centreline found.")
          (progn
            (setq k 0)
            (foreach o ours
              (setq k (1+ k) r (acl:near o dl 0.5))
              (acl:out (strcat "   ours " (itoa k) ": " (acl:fmt (/ (vlax-curve-getDistAtParam o (vlax-curve-getEndParam o)) csf) 2) " m, "
                               (acl:fmt (car r) 0) " m of it on the drafter's line; farthest " (acl:fmt (cadr r) 2) " m away")))
            (setq k 0)
            (foreach o dl
              (setq k (1+ k) r (acl:near o ours 0.5))
              (acl:out (strcat "   drafter " (itoa k) ": " (acl:fmt (/ (vlax-curve-getDistAtParam o (vlax-curve-getEndParam o)) csf) 2) " m from "
                               (acl:xy (vlax-curve-getStartPoint o)) ", " (acl:fmt (car r) 0) " m of it on ours; farthest " (acl:fmt (cadr r) 2) " m away")))))))
     (acl:out "")
     (if acl:notes
       (progn (acl:out "NOTES:") (foreach m (reverse acl:notes) (acl:out (strcat "   - " m))))
       (acl:out "NOTES: none."))
     (if acl:runs (acl:out "U removes the test centreline."))
     (acl:show)))
  (princ)
)

(princ "\nAutoCentreline.lsp loaded: AUTOCL (test: draws a centreline from the road outline on a test layer).")
(princ)
