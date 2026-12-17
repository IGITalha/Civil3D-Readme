;;; AreaInfo.lsp - AREAINFO: area tables, step 0 (2026-12-14)
;;;
;;; Reads the drawing and prints on the command line:
;;;   1. every layer with polylines in model space (closed count, ground ha, open count)
;;;   2. the Area Required table only, for now (2026-12-15); road width from the layer name (B20)
;;;   3. notes (width not set, no centreline, open polylines, shapes that can't be measured)
;;;      + length checks (2026-12-16): centreline pieces on top of each other; centreline longer than area / width
;;; Compare it with the signed PDF. Nothing in the drawing changes: the regions it makes to
;;; measure overlaps are deleted again before it ends (also on Esc / error).
;;;
;;; Load: APPLOAD this file (or drag it in), then type AREAINFO. The output is saved in
;;; Documents\AreaInfo\<drawing>.txt (Claude can read it from there) and opens in Notepad when there are notes.
;;; Then it asks to place the table on the page (paper space), drawn like ARTS draws it; one U removes it.

(vl-load-com)

(setq ai:K 2.4710538146717
      ai:TextLayer "Areas Linework-Text and Centreline"
      ai:DispLayer "Areas Linework-Existing Disposition"
      ai:CutLayer "Areas Linework-Existing Cut"
      ai:WetLayer "Areas Linework-Wetland"
      ai:WetLayers '("AREAS LINEWORK-WETLAND" "TOPO-WETLAND")   ; 2026-12-14 test: 26100 has its wetland on Topo-Wetland only
      ai:PropRows '(("PROP-WS" . "Pad Site") ("PROP-AR" . "Access Road") ("PROP-RW" . "Right-of-Way") ("PROP-RISER" . "Riser Site"))
)

;;; ---------- small helpers ----------
(defun ai:r3 (x) (/ (fix (+ (* x 1000.0) (if (minusp x) -0.5 0.5))) 1000.0))
(defun ai:r2 (x) (/ (fix (+ (* x 100.0) (if (minusp x) -0.5 0.5))) 100.0))
(defun ai:ac (ha) (ai:r2 (* ha ai:K)))
(defun ai:padl (s n) (while (< (strlen s) n) (setq s (strcat " " s))) s)
(defun ai:padr (s n) (if (> (strlen s) n) (setq s (substr s 1 n))) (while (< (strlen s) n) (setq s (strcat s " "))) s)
(defun ai:fmt (x d / z s) (setq z (getvar "DIMZIN")) (setvar "DIMZIN" 0) (setq s (rtos x 2 d)) (setvar "DIMZIN" z) s)   ; keeps trailing zeros (20.00)
(defun ai:h (x) (ai:padl (ai:fmt x 3) 9))
(defun ai:a (x) (ai:padl (ai:fmt x 2) 8))
(defun ai:out (s) (setq ai:buf (cons s ai:buf)) (princ (strcat "\n" s)))
;;; save the output to Documents\AreaInfo\<drawing>.txt and open it in Notepad (monospaced, next to the PDF)
(defun ai:show (open-p / dir fn f)
  (setq dir (strcat (getenv "USERPROFILE") "\\Documents\\AreaInfo"))
  (vl-mkdir dir)
  (setq fn (strcat dir "\\" (vl-filename-base (getvar "DWGNAME")) ".txt"))
  (if (setq f (open fn "w"))
    (progn (foreach l (reverse ai:buf) (write-line l f)) (close f) (if open-p (startapp "notepad" (strcat "\"" fn "\""))) (princ (strcat "\nSaved: " fn)))
    (princ (strcat "\nCould not write " fn)))
  (setq ai:buf nil)
)

(defun ai:propRow (lay)                                              ; Prop-AR, Prop-AR 20, Prop-AR Variable (not Prop-AR-Hatch)
  (if (wcmatch (strcase lay) "PROP-AR,PROP-AR *") "Access Road" (cdr (assoc (strcase lay) ai:PropRows))))
(defun ai:arWidth (lay / s v)                                         ; "Prop-AR 20" -> "20.00", "Prop-AR Variable" -> "Variable Width", else nil
  (setq s (vl-string-trim " " (substr lay 8)))
  (cond ((= s "") nil)
        ((= (strcase s) "VARIABLE") "Variable Width")
        ((and (setq v (distof s 2)) (> v 0)) (ai:fmt v 2))
        (T nil)))
(defun ai:lenIn (sec c / L ds a tot)                                  ; length of curve c inside closed shape sec, cut at sec's edges
  (setq L (vlax-curve-getDistAtParam c (vlax-curve-getEndParam c)) ds (list 0.0 L) a (vlax-invoke c 'IntersectWith sec acExtendNone))
  (while a
    (setq ds (cons (vlax-curve-getDistAtPoint c (vlax-curve-getClosestPointTo c (list (car a) (cadr a) (caddr a)))) ds) a (cdddr a)))
  (setq ds (vl-sort ds '<) tot 0.0)
  (while (cdr ds)
    (if (and (> (- (cadr ds) (car ds)) 1e-6)
             (ai:inside (ai:pts sec) (vlax-curve-getPointAtDist c (/ (+ (car ds) (cadr ds)) 2.0))))
      (setq tot (+ tot (- (cadr ds) (car ds)))))
    (setq ds (cdr ds)))
  tot
)
(defun ai:onTop (c others / L st d p hit q)                           ; metres of curve c lying within 1 m of another curve in others (a copy on top)
  (setq L (vlax-curve-getDistAtParam c (vlax-curve-getEndParam c)) st 1.0 d 0.0 hit 0)
  (while (<= d L)
    (setq p (vlax-curve-getPointAtDist c d))
    (if (and p (vl-some '(lambda (x) (and (not (equal x c)) (setq q (vlax-curve-getClosestPointTo x p)) (< (distance p q) 1.0))) others))
      (setq hit (1+ hit)))
    (setq d (+ d st)))
  (* hit st)
)
(defun ai:plots-p (lay / e) (and (setq e (tblobjname "LAYER" lay)) (/= 0 (cdr (assoc 290 (entget e))))))
(defun ai:wsRow (lay)
  (cond ((not (wcmatch (strcase lay) "WORKSPACE*")) nil)
        ((wcmatch lay "*-*") nil)                                     ; Workspace-Hatch, Workspace-Label
        ((= (strcase lay) "WORKSPACE") "TWS")
        ((= (strcase lay) "WORKSPACE TEMP INDUSTRIAL ACCESS") "TIA")
        (T (vl-string-trim " " (substr lay 10)))
  )
)
(defun ai:areaLayer-p (lay) (or (ai:propRow lay) (ai:wsRow lay) (wcmatch (strcase lay) "AREAS LINEWORK*")))

(defun ai:pts (o / c l)                                               ; 2D vertices of a LWPOLYLINE
  (setq c (vlax-get o 'Coordinates))
  (while c (setq l (cons (list (car c) (cadr c)) l) c (cddr c)))
  (reverse l)
)
(defun ai:closed-p (o / p)
  (or (= :vlax-true (vla-get-Closed o))
      (and (> (length (setq p (ai:pts o))) 2) (< (distance (car p) (last p)) 0.001)))
)
(defun ai:inside (pts p / in j a b)                                   ; ray casting
  (setq in nil j (last pts))
  (foreach a pts
    (setq b j)
    (if (and (/= (> (cadr a) (cadr p)) (> (cadr b) (cadr p)))
             (< (car p) (+ (car a) (/ (* (- (car b) (car a)) (- (cadr p) (cadr a))) (- (cadr b) (cadr a))))))
      (setq in (not in)))
    (setq j a)
  )
  in
)
(defun ai:centre (pts / xs ys)
  (setq xs (mapcar 'car pts) ys (mapcar 'cadr pts))
  (strcat (rtos (/ (+ (apply 'min xs) (apply 'max xs)) 2.0) 2 1) "," (rtos (/ (+ (apply 'min ys) (apply 'max ys)) 2.0) 2 1))
)
(defun ai:xy (p) (strcat (ai:fmt (car p) 1) "," (ai:fmt (cadr p) 1)))
(defun ai:plain (s / i)                                               ; drop MTEXT codes like \A1; {\fArial;...}
  (setq s (vl-string-trim " {}" s))
  (while (setq i (vl-string-search ";" s)) (setq s (substr s (+ i 2))))
  (vl-string-trim " {}" s)
)

;;; regions (temporary; every one is remembered in ai:temp and deleted at the end)
(defun ai:region (o / r)
  (setq r (vl-catch-all-apply 'vla-AddRegion
            (list ai:ms (vlax-make-variant (vlax-safearray-fill (vlax-make-safearray vlax-vbObject '(0 . 0)) (list o))))))
  (if (vl-catch-all-error-p r)
    nil
    (progn (setq r (car (vlax-safearray->list (vlax-variant-value r)))) (setq ai:temp (cons r ai:temp)) r)
  )
)
(defun ai:copy (r / c) (setq c (vla-Copy r)) (setq ai:temp (cons c ai:temp)) c)
(defun ai:overlap (r u / a b res)                                     ; area of r inside u (drawing units)
  (if (null u)
    0.0
    (progn
      (setq a (ai:copy r) b (ai:copy u))
      (setq res (vl-catch-all-apply 'vla-Boolean (list a acIntersection b)))
      (if (vl-catch-all-error-p res) 0.0 (vla-get-Area a))
    )
  )
)
(defun ai:cleanup ()
  (foreach r ai:temp (if (and r (not (vlax-erased-p r))) (vl-catch-all-apply 'vla-Delete (list r))))
  (setq ai:temp nil)
)

;;; add v to the numbers stored under key in an assoc list: (key n1 n2 ...)
(defun ai:addto (lst key vals / old)
  (if (setq old (assoc key lst))
    (subst (cons key (mapcar '+ (cdr old) vals)) old lst)
    (append lst (list (cons key vals)))
  )
)

;;; ---------- the command ----------
;;; 2026-12-15: Area Required only (Talha: one table at a time, find the calc bugs first).
;;; Road width (DECISIONS B20): the road outline stays on Prop-AR; its width sections are closed shapes on non-plotting
;;; Prop-AR 20 / Prop-AR 18 ... / Prop-AR Variable. One row per section layer. Sections are checked against the outline;
;;; Prop-AR is only checked, never a row: an outline with no sections is a warning, not in the table. Prop-RW: width still from the text inside it.
(defun c:AREAINFO (/ *error* arLine csf ha ss i o lay pts row inv notes pieces texts lines u-disp r
                     w len inside anyT byLay t1 lp key nm road arRows tH tA tL tRows ans outlines secs ro cov secTot covTot plotLays clUse li x n u noSec cls)
  (defun *error* (m) (ai:cleanup) (ai:undoEnd) (if (not (wcmatch (strcase m) "*CANCEL*,*QUIT*")) (princ (strcat "\nAREAINFO: " m))) (princ))
  (setq ai:temp nil ai:buf nil ai:undo nil
        ai:ms (vla-get-ModelSpace (vla-get-ActiveDocument (vlax-get-acad-object)))
        csf (getvar "USERR1") notes nil)
  (if (<= csf 0.0) (setq notes (cons "USERR1 (CSF) is 0: CSF = 1 used (grid, not ground)." notes) csf 1.0))
  (defun ha (a) (/ a 10000.0 csf csf))

  ;; texts and lines on every layer: (string point layer) / (middle length layer)
  (if (setq ss (ssget "_X" '((0 . "TEXT,MTEXT,LINE,LWPOLYLINE") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq o (vlax-ename->vla-object (ssname ss (setq i (1- i)))))
      (cond ((wcmatch (vla-get-ObjectName o) "AcDbText,AcDbMText")
             (setq texts (cons (list (ai:plain (vla-get-TextString o)) (vlax-get o 'InsertionPoint) (vla-get-Layer o)) texts)))
            ((or (= (vla-get-ObjectName o) "AcDbLine")
                 (and (= (vla-get-ObjectName o) "AcDbPolyline") (not (ai:closed-p o))))
             (setq lines (cons (list (vlax-curve-getPointAtDist o (/ (vla-get-Length o) 2.0)) (vla-get-Length o) (vla-get-Layer o) o) lines)))
      )
    )
  )

  ;; every LWPOLYLINE in model space
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq o (vlax-ename->vla-object (ssname ss (setq i (1- i)))) lay (vla-get-Layer o))
      (if (not (ai:closed-p o))
        (progn
          (setq inv (ai:addto inv lay (list 0 0.0 1)))
          (if (ai:propRow lay)
            (setq notes (cons (strcat "Open polyline on \"" lay "\" at " (ai:centre (ai:pts o)) ": not measured (only closed shapes count).") notes))))
        (progn
          (setq inv (ai:addto inv lay (list 1 (ha (vla-get-Area o)) 0)))
          (cond
            ;; existing disposition: one region (shapes overlapping each other counted once); splits the pad into Existing / Extension
            ((= (strcase lay) (strcase ai:DispLayer))
             (if (setq r (ai:region o))
               (if u-disp (vla-Boolean u-disp acUnion r) (setq u-disp r))
               (setq notes (cons (strcat "Shape on \"" lay "\" at " (ai:centre (ai:pts o)) " can't be measured (crosses itself?).") notes))))
            ;; the road outline (plots): checked against its sections, not a row itself
            ((= (strcase lay) "PROP-AR") (setq outlines (cons o outlines)))
            ;; Area Required rows: pad, road width sections, right-of-way, riser
            ((setq row (ai:propRow lay))
             (setq pieces (cons (list o lay row) pieces))
             (if (and (= row "Access Road") (ai:plots-p lay) (not (member lay plotLays))) (setq plotLays (cons lay plotLays))))
          )
        )
      )
    )
  )

  ;; measure each piece: lp = (name area within-disposition length road?)
  (setq lp nil)
  (foreach p pieces
    (setq o (car p) lay (cadr p) row (caddr p) pts (ai:pts o) w 0.0 len 0.0 key nil
          road (wcmatch (strcase lay) "PROP-AR,PROP-AR *,PROP-RW"))
    (if (= row "Pad Site")
      (if (setq r (ai:region o))
        (setq w (ha (ai:overlap r u-disp)))
        (setq notes (cons (strcat "Pad Site at " (ai:centre pts) " can't be measured for the existing disposition (crosses itself?).") notes))))
    (cond
      ;; access road section: width from its layer name (B20)
      ((= row "Access Road")
       (setq key (ai:arWidth lay))
       (if (setq r (ai:region o)) (setq secs (cons (list r (ha (vla-get-Area o))) secs))
           (setq notes (cons (strcat "Road section on \"" lay "\" at " (ai:centre pts) " can't be measured (crosses itself?).") notes)))
       (if (null key)
         (setq notes (cons (strcat "Road section at " (ai:centre pts) " is on \"" lay "\": can't read a width from the layer name (use e.g. Prop-AR 20 or Prop-AR Variable).") notes))))
      ;; right-of-way: width from the text inside it, as before (B20 open: Prop-RW <width> too?)
      ((= row "Right-of-Way")
       (setq inside nil anyT nil)
       (foreach t1 texts
         (if (and (/= (car t1) "") (ai:inside pts (cadr t1)))
           (if (= (strcase (caddr t1)) (strcase ai:TextLayer))
             (if (not (member (car t1) inside)) (setq inside (cons (car t1) inside)))
             (setq anyT (cons t1 anyT)))))
       (cond ((= 1 (length inside)) (setq key (car inside)))
             (inside (setq key (car inside)) (setq notes (cons (strcat "Right-of-Way at " (ai:centre pts) ": " (itoa (length inside)) " texts inside it (used " key ").") notes)))
             (T (setq notes (cons (strcat "Right-of-Way at " (ai:centre pts) ": no width text inside it on \"" ai:TextLayer "\".") notes)))))
    )
    (if road
      (progn
        ;; length: the centreline (text layer) inside this piece, cut at its edges; other lines only listed if none
        (setq byLay nil)
        (foreach l lines
          (if (= (strcase (caddr l)) (strcase ai:TextLayer))
            (if (> (setq li (ai:lenIn o (cadddr l))) 0.01)
              (setq len (+ len li)
                    clUse (cons (list (cadddr l) (strcat (if key key "(width not set)") " " row) (/ li csf)) clUse)))
            (if (ai:inside pts (car l)) (setq byLay (ai:addto byLay (caddr l) (list 1 (cadr l)))))))
        (setq len (/ len csf))
        (if (= len 0.0)
          (setq notes (cons (strcat row " at " (ai:centre pts) " (" lay "): no centreline inside it on \"" ai:TextLayer "\" (length 0). Lines inside: "
                                    (if byLay (apply 'strcat (mapcar '(lambda (x) (strcat (car x) " " (itoa (cadr x)) " piece(s) " (ai:fmt (/ (caddr x) csf) 1) " m; ")) byLay)) "none"))
                            notes)))))
    (setq nm (if road (strcat (if key key "(width not set)") " " row) row))
    (setq lp (cons (list nm (ha (vla-get-Area o)) w len road) lp))
  )

  ;; road outlines (Prop-AR) against their width sections (B20)
  (setq secTot 0.0 covTot 0.0 noSec 0)
  (foreach x secs (setq secTot (+ secTot (cadr x))))
  (foreach o outlines
    (setq pts (ai:pts o) cov 0.0)
    (if (setq ro (ai:region o))
      (progn
        (foreach x secs (setq cov (+ cov (ha (ai:overlap ro (car x))))))
        (setq covTot (+ covTot cov))
        (cond
          ((< cov 0.0005)                                               ; no sections: never a row (Prop-AR only checks), a warning
           (setq noSec (1+ noSec))
           (setq notes (cons (strcat "WARNING: road on Prop-AR at " (ai:centre pts) " (" (ai:fmt (ha (vla-get-Area o)) 3)
                                     " ha) has no width pieces on Prop-AR <width> / Prop-AR Variable: NOT in the table. Draw its pieces, or delete it if it's a leftover copy.") notes)))
          ((>= (abs (- (ha (vla-get-Area o)) cov)) 0.0005)
           (setq notes (cons (strcat "Road at " (ai:centre pts) ": its sections cover " (ai:fmt cov 3) " ha of " (ai:fmt (ha (vla-get-Area o)) 3)
                                     " ha (" (if (< cov (ha (vla-get-Area o))) "a gap" "sections overlap each other") ")."
                                     (if (> cov (ha (vla-get-Area o))) "" " The table uses the sections.")) notes)))))
      (setq notes (cons (strcat "Road outline at " (ai:centre pts) " can't be measured (crosses itself?).") notes))))
  (if (and secs (null outlines)) (setq notes (cons "Road sections found but no road outline on Prop-AR: sections used, nothing to check them against." notes)))
  (if (and outlines (>= (- secTot covTot) 0.0005))
    (setq notes (cons (strcat "Road sections reach " (ai:fmt (- secTot covTot) 3) " ha outside the road outline(s) on Prop-AR.") notes)))
  (foreach l plotLays (setq notes (cons (strcat "Layer \"" l "\" plots: set it to No Plot (sections must not show on the plan).") notes)))

  ;; rows: pad together, one row per road width; round once (B8)
  (setq arRows nil)
  (foreach p lp (setq arRows (ai:addto arRows (car p) (list (nth 1 p) (nth 2 p) (nth 3 p)))))
  (setq arRows (mapcar '(lambda (x) (list (car x) (ai:r3 (nth 1 x)) (ai:r3 (nth 2 x)) (nth 3 x))) arRows))
  (setq arRows (vl-sort arRows '(lambda (a b) (if (= (wcmatch (car a) "*Site") (wcmatch (car b) "*Site")) (< (car a) (car b)) (wcmatch (car a) "*Site")))))
  (if (null lp) (setq notes (cons "No closed polylines on Prop-WS / Prop-AR* / Prop-RW / Prop-Riser." notes)))
  ;; length check (2026-12-16): cut corners only make area / width longer than the centreline, so a centreline
  ;; clearly longer than area / width means extra lines on the centreline layer (26095: a copy + a measuring line)
  (foreach x arRows
    (if (and (wcmatch (car x) "*Access Road,*Right-of-Way")
             (setq i (vl-string-search " " (car x)))
             (setq w (distof (substr (car x) 1 i) 2)) (> w 0) (> (nth 3 x) 0.0))   ; "20.00 Access Road" -> 20; Variable has none
      (progn
        (setq u (/ (* (nth 1 x) 10000.0) w))                            ; ground m, from the row's ground ha
        (if (> (nth 3 x) (+ u (max 5.0 (* 0.05 u))))
          (setq notes (cons (strcat "WARNING: " (car x) ": centreline is " (itoa (fix (+ (nth 3 x) 0.999999))) " m but area / width is only about "
                                    (itoa (fix (+ u 0.5))) " m. Extra lines on \"" ai:TextLayer "\"? See list 3.") notes))))))

  ;; ---------- print ----------
  (ai:out "")
  (ai:out (strcat "AREAINFO  (CSF " (ai:fmt csf 6) ", read only)  - Area Required only"))
  (ai:out "")
  (ai:out "1. LAYERS WITH POLYLINES                        closed        ha   open")
  (foreach x (vl-sort inv '(lambda (a b) (< (strcase (car a)) (strcase (car b)))))
    (if (or (> (nth 1 x) 0) (ai:areaLayer-p (car x)))
      (ai:out (strcat "   " (ai:padr (car x) 44) (ai:padl (itoa (nth 1 x)) 6) (ai:padl (ai:fmt (nth 2 x) 3) 10)
                      (ai:padl (if (> (nth 3 x) 0) (itoa (nth 3 x)) "") 7)))))
  (if (not (assoc ai:DispLayer inv)) (ai:out (strcat "   " (ai:padr ai:DispLayer 44) "  (none)")))

  (ai:out "")
  (ai:out "2. AREA REQUIRED                                Hectares    Acres  Length")
  (setq tH 0.0 tA 0.0 tL 0)
  (setq tRows nil)
  (defun arLine (nm h a l) (setq tH (+ tH h) tA (+ tA a) tRows (cons (list nm (ai:fmt h 3) (ai:fmt a 2) l) tRows)) (ai:out (strcat "   " (ai:padr nm 42) (ai:h h) (ai:a a) (ai:padl l 8))))
  (foreach x arRows
    (if (and (= (car x) "Pad Site") (> (nth 2 x) 0.0) (< (nth 2 x) (nth 1 x)))
      (progn (arLine "Pad Site (Existing)" (nth 2 x) (ai:ac (nth 2 x)) "-")                       ; B16 / B17: the rest is subtracted, ha and acres
             (arLine "Pad Site (Extension)" (ai:r3 (- (nth 1 x) (nth 2 x))) (ai:r2 (- (ai:ac (nth 1 x)) (ai:ac (nth 2 x)))) "-"))
      (progn
        (setq len (if (wcmatch (car x) "*Access Road,*Right-of-Way") (fix (+ (nth 3 x) 0.999999)) nil))   ; length rounded up to the metre
        (if len (setq tL (+ tL len)))
        (arLine (car x) (nth 1 x) (ai:ac (nth 1 x)) (if len (itoa len) "-"))
      )
    )
  )
  (ai:out (strcat "   " (ai:padr "Total" 42) (ai:h (ai:r3 tH)) (ai:a (ai:r2 tA)) (ai:padl (if (> tL 0) (itoa tL) "-") 8)))
  (setq tRows (append (list (list "AREA REQUIRED") (list "" "Hectares" "Acres" "Length"))
                      (reverse tRows)
                      (list (list "Total" (ai:fmt (ai:r3 tH) 3) (ai:fmt (ai:r2 tA) 2) (if (> tL 0) (itoa tL) "-")))))

  ;; every centreline piece: its length, ends, and how much of it is counted in each row (finds doubles and strays)
  (ai:out "")
  (ai:out (strcat "3. CENTRELINE PIECES on \"" ai:TextLayer "\" (ground m)"))
  (setq n 0 cls nil)
  (foreach l lines (if (= (strcase (caddr l)) (strcase ai:TextLayer)) (setq cls (cons (cadddr l) cls))))
  (foreach l lines
    (if (= (strcase (caddr l)) (strcase ai:TextLayer))
      (progn
        (setq o (cadddr l) n (1+ n))
        (ai:out (strcat "   " (itoa n) ". " (ai:fmt (/ (cadr l) csf) 1) " m  from " (ai:xy (vlax-curve-getStartPoint o)) " to " (ai:xy (vlax-curve-getEndPoint o))))
        ;; a piece on top of another (2026-12-16, 26095 line 4): that stretch is counted twice. Pieces meeting end to end touch ~1 m only.
        (if (>= (setq li (/ (ai:onTop o cls) csf)) 5.0)
          (progn
            (ai:out (strcat "        << " (ai:fmt li 0) " m of it lies on top of another centreline piece: counted twice"))
            (setq notes (cons (strcat "WARNING: centreline piece " (itoa n) " (" (ai:fmt (/ (cadr l) csf) 1) " m) lies on top of another piece for "
                                      (ai:fmt li 0) " m, so that stretch is counted twice. Delete the copy.") notes))))
        (setq x nil)
        (foreach u clUse (if (equal (car u) o) (setq x (cons u x))))
        (if x
          (foreach u (reverse x) (ai:out (strcat "        " (ai:fmt (caddr u) 1) " m in " (cadr u))))
          (ai:out "        not inside any road: not counted")))))
  (if (= n 0) (ai:out "   (none)"))

  (ai:out "")
  (if notes
    (progn (ai:out "NOTES:") (foreach m (reverse notes) (ai:out (strcat "   - " m))))
    (ai:out "NOTES: none."))
  (ai:out (strcat "Drawing: " (getvar "DWGPREFIX") (getvar "DWGNAME")))
  (ai:out "Compare with the signed PDF.")

  (ai:cleanup)
  (ai:show (or notes (not arRows)))                                  ; Notepad only when there is something to read
  ;; place the table on the page, like ARTS (same company table functions, same look)
  (if arRows
    (progn
      (if (> noSec 0) (princ (strcat "\nWARNING: " (itoa noSec) " road(s) on Prop-AR have no width pieces and are NOT in the table (see the notes).")))
      (initget "Yes No")
      (setq ans (getkword "\nPlace the Area Required table on the page? [Yes/No] <Yes>: "))
      (if (/= ans "No") (ai:place tRows))))
  (princ)
)

;;; the existing AREA REQUIRED table on this layout (the signed one), or nil
(defun ai:oldTable (/ ss i o hit)
  (if (setq ss (ssget "_X" (list '(0 . "ACAD_TABLE") (cons 410 (getvar "CTAB")))))
    (repeat (setq i (sslength ss))
      (setq o (vlax-ename->vla-object (ssname ss (setq i (1- i)))))
      (if (and (not hit) (wcmatch (strcase (ai:plain (vla-GetText o 0 0))) "AREA REQUIRED*")) (setq hit o))))
  hit
)
(defun ai:bbox (o / a b) (vla-GetBoundingBox o 'a 'b) (list (vlax-safearray->list a) (vlax-safearray->list b)))

;;; draw the table in paper space with the company library (loaded at startup from O:), like ARTS.
;;; Never touches the existing table: ours goes right next to it (tops level), else the drafter drags it into place.
;;; One U removes it. tRows: ("AREA REQUIRED") ("" "Hectares" "Acres" "Length") rows... ("Total" ...)
(defun ai:place (tRows / doc t1 ss pt old ob nb)
  (if (not (and igl-table-AddStandard igl-table-EndStandard igl-SwitchToPaperSpace igl-ss-drag-move))
    (princ "\nAREAINFO: the company library (Integrated Geomatics-2026.lsp) is not loaded: table not placed.")
    (progn
      (setq doc (vla-get-ActiveDocument (vlax-get-acad-object)))
      (vla-StartUndoMark doc) (setq ai:undo doc)
      (igl-SwitchToPaperSpace)
      (setq old (ai:oldTable)                                          ; look before drawing ours (it says AREA REQUIRED too)
            pt (getvar "VIEWCTR")
            t1 (igl-table-AddStandard pt tRows (list -56.95 -13.0 -13.0 -13.0)))   ; ARTS's widths
      (vla-SetRowHeight t1 0 5.0)
      (vla-SetRowHeight t1 1 4.0)
      (vla-SetAlignment t1 acDataRow acMiddleCenter)
      (igl-table-SetColumnAlignment t1 0 2 acMiddleLeft)
      (setq ss (igl-table-EndStandard (ssadd (vlax-vla-object->ename t1)) t))     ; border + wipeout + group, like ARTS
      (if old
        (progn                                                          ; side by side: our top-left 8 units right of the old table's top-right
          (setq ob (ai:bbox old) nb (ai:bbox t1))
          (command "_.MOVE" ss "" "_NONE" (list (car (car nb)) (cadr (cadr nb)))
                   "_NONE" (list (+ (car (cadr ob)) 8.0) (cadr (cadr ob))))
          (princ "\nAREAINFO table placed to the right of the existing AREA REQUIRED table (that one is unchanged)."))
        (progn
          (princ "\nNo existing AREA REQUIRED table on this layout: place it yourself.")
          (igl-ss-drag-move ss pt "\nSpecify table location: ")))
      (ai:undoEnd)
      (princ "\nU removes the new table.")
    )
  )
)
(defun ai:undoEnd () (if ai:undo (progn (vla-EndUndoMark ai:undo) (setq ai:undo nil))))

;;; ---------- AREALAYERS: create the area layers the drawing is missing (never changes existing ones) ----------
;;; (name  look-like-layer  colour-if-that-layer-is-missing)  DECISIONS B13 / B14
(setq ai:AreaLayers
  '(("Areas Linework-Text and Centreline" nil 3)
    ("Areas Linework-Existing Disposition" nil 4)
    ("Areas Linework-Existing Cut" "Areas Linework-Existing Disposition" 4)
    ("Areas Linework-Road Allowance" "Areas Linework" 2)
    ("Areas Linework-Wetland" nil 2)
    ("Workspace Work Camp" "Workspace" 26)
    ("Workspace Campsite" "Workspace" 26)
    ("Workspace Push Out" "Workspace" 26)
    ("Workspace Stockpile" "Workspace" 26)))

(defun c:AREALAYERS (/ lays made like new)
  (setq lays (vla-get-Layers (vla-get-ActiveDocument (vlax-get-acad-object))) made nil)
  (foreach x ai:AreaLayers
    (if (not (tblsearch "LAYER" (car x)))
      (progn
        (setq new (vla-Add lays (car x)))
        (if (and (cadr x) (tblsearch "LAYER" (cadr x)))
          (progn
            (setq like (vla-Item lays (cadr x)))
            (vla-put-TrueColor new (vla-get-TrueColor like))
            (vla-put-Linetype new (vla-get-Linetype like))
            (vla-put-Lineweight new (vla-get-Lineweight like)))
          (vla-put-Color new (caddr x)))
        (setq made (cons (car x) made)))))
  (if made
    (princ (strcat "\nAREALAYERS: created " (apply 'strcat (mapcar '(lambda (n) (strcat n "; ")) (reverse made)))))
    (princ "\nAREALAYERS: all the area layers already exist."))
  (princ)
)

(princ "\nAreaInfo.lsp loaded: AREAINFO (read only), AREALAYERS (adds missing area layers).")
(princ)
