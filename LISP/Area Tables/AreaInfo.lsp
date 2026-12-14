;;; AreaInfo.lsp - AREAINFO: area tables, step 0 (2026-12-14)
;;;
;;; Reads the drawing and prints on the command line:
;;;   1. every layer with polylines in model space (closed count, ground ha, open count)
;;;   2. the 5 area tables worked out with DECISIONS B8-B16, from the layers drawings have today
;;;   3. notes (no width text, no centreline, shapes that can't be measured)
;;; Compare it with the signed PDF. Nothing in the drawing changes: the regions it makes to
;;; measure overlaps are deleted again before it ends (also on Esc / error).
;;;
;;; Load: APPLOAD this file (or drag it in), then type AREAINFO. The output opens in Notepad
;;; and is saved in Documents\AreaInfo\<drawing>.txt (Claude can read it from there).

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
(defun ai:h (x) (ai:padl (rtos x 2 3) 9))
(defun ai:a (x) (ai:padl (rtos x 2 2) 8))
(defun ai:out (s) (setq ai:buf (cons s ai:buf)) (princ (strcat "\n" s)))
;;; save the output to Documents\AreaInfo\<drawing>.txt and open it in Notepad (monospaced, next to the PDF)
(defun ai:show (/ dir fn f)
  (setq dir (strcat (getenv "USERPROFILE") "\\Documents\\AreaInfo"))
  (vl-mkdir dir)
  (setq fn (strcat dir "\\" (vl-filename-base (getvar "DWGNAME")) ".txt"))
  (if (setq f (open fn "w"))
    (progn (foreach l (reverse ai:buf) (write-line l f)) (close f) (startapp "notepad" (strcat "\"" fn "\"")) (princ (strcat "\nSaved: " fn)))
    (princ (strcat "\nCould not write " fn)))
  (setq ai:buf nil)
)

(defun ai:propRow (lay) (cdr (assoc (strcase lay) ai:PropRows)))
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
(defun c:AREAINFO (/ *error* arLine csf ha ss i o lay pts row inv notes pieces texts lines u-disp u-cut u-wet r
                     w c wt len inside anyT byLay t1 u-bush cutFromBush a lp key arRows wsRows dtRows tH tA tL x y n arTotal wet up rType)
  (defun *error* (m) (ai:cleanup) (if (not (wcmatch (strcase m) "*CANCEL*,*QUIT*")) (princ (strcat "\nAREAINFO: " m))) (princ))
  (setq ai:temp nil ai:buf nil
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
             (setq lines (cons (list (vlax-curve-getPointAtDist o (/ (vla-get-Length o) 2.0)) (vla-get-Length o) (vla-get-Layer o)) lines)))
      )
    )
  )

  ;; every LWPOLYLINE in model space
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq o (vlax-ename->vla-object (ssname ss (setq i (1- i)))) lay (vla-get-Layer o))
      (if (not (ai:closed-p o))
        (setq inv (ai:addto inv lay (list 0 0.0 1)))
        (progn
          (setq inv (ai:addto inv lay (list 1 (ha (vla-get-Area o)) 0)))
          (cond
            ;; overlap layers: one region per layer (shapes overlapping each other counted once)
            ((= (strcase lay) "TOPO-BUSH")                          ; bush line: ground inside it is treed (test 2026-12-14)
             (if (setq r (ai:region o)) (if u-bush (vla-Boolean u-bush acUnion r) (setq u-bush r))))
            ((or (member (strcase lay) (mapcar 'strcase (list ai:DispLayer ai:CutLayer))) (member (strcase lay) ai:WetLayers))
             (if (setq r (ai:region o))
               (cond ((= (strcase lay) (strcase ai:DispLayer)) (if u-disp (vla-Boolean u-disp acUnion r) (setq u-disp r)))
                     ((= (strcase lay) (strcase ai:CutLayer)) (if u-cut (vla-Boolean u-cut acUnion r) (setq u-cut r)))
                     (T (if u-wet (vla-Boolean u-wet acUnion r) (setq u-wet r))))
               (setq notes (cons (strcat "Shape on \"" lay "\" at " (ai:centre (ai:pts o)) " can't be measured (crosses itself?).") notes)))
            )
            ;; area rows
            ((setq row (cond ((ai:propRow lay)) ((ai:wsRow lay))))
             (setq pieces (cons (list o lay row (if (ai:propRow lay) T nil)) pieces)))
          )
        )
      )
    )
  )

  ;; measure each piece: (row prop width A W C Wt len road)
  (setq lp nil)
  (foreach p pieces
    (setq o (car p) lay (cadr p) row (caddr p) pts (ai:pts o) r (ai:region o) w 0.0 c 0.0 wt 0.0 len 0.0 key "")
    (if r
      (setq w (ha (ai:overlap r u-disp)) wt (ha (ai:overlap r u-wet))
            c (cond (u-cut (ha (ai:overlap r u-cut)))
                    (u-bush (setq cutFromBush T) (- (ha (vla-get-Area o)) (ha (ai:overlap r u-bush))))   ; cleared = outside the bush
                    (T 0.0)))
      (setq notes (cons (strcat row " at " (ai:centre pts) " can't be measured for overlaps (crosses itself?).") notes)))
    (if (member (strcase lay) '("PROP-AR" "PROP-RW"))
      (progn
        ;; width: text inside the road on the text layer; else a width-like text (15.00, Variable ...) on any layer
        (setq inside nil anyT nil)
        (foreach t1 texts
          (if (and (/= (car t1) "") (ai:inside pts (cadr t1)))
            (if (= (strcase (caddr t1)) (strcase ai:TextLayer))
              (if (not (member (car t1) inside)) (setq inside (cons (car t1) inside)))
              (setq anyT (cons t1 anyT)))))
        (cond ((= 1 (length inside)) (setq key (car inside)))
              (inside (setq key (car inside)) (setq notes (cons (strcat row " at " (ai:centre pts) ": " (itoa (length inside)) " texts inside it (used " key ").") notes)))
              ((setq t1 (vl-some '(lambda (x) (if (wcmatch (strcase (car x)) "#*.##,VARIABLE*") x)) anyT))
               (setq key (car t1))
               (setq notes (cons (strcat row " at " (ai:centre pts) ": width \"" key "\" taken from layer \"" (caddr t1) "\" (not on \"" ai:TextLayer "\").") notes)))
              (T (setq key "?")
                 (setq notes (cons (strcat row " at " (ai:centre pts) ": no width text inside it. Texts inside: "
                                           (if anyT (apply 'strcat (mapcar '(lambda (x) (strcat "\"" (car x) "\" on " (caddr x) "; ")) anyT)) "none")) notes))))
        ;; length: lines inside on the text layer; else list what lines are inside, by layer
        (setq byLay nil)
        (foreach l lines
          (if (ai:inside pts (car l))
            (if (= (strcase (caddr l)) (strcase ai:TextLayer))
              (setq len (+ len (cadr l)))
              (setq byLay (ai:addto byLay (caddr l) (list 1 (cadr l)))))))
        (setq len (/ len csf))
        (if (= len 0.0)
          (setq notes (cons (strcat row " at " (ai:centre pts) ": no centreline inside it on \"" ai:TextLayer "\" (length 0). Lines inside: "
                                    (if byLay (apply 'strcat (mapcar '(lambda (x) (strcat (car x) " " (itoa (cadr x)) " piece(s) " (rtos (/ (caddr x) csf) 2 1) " m; ")) byLay)) "none"))
                            notes)))
      )
    )
    (setq lp (cons (list row (cadddr p) key (ha (vla-get-Area o)) w c wt len (member (strcase lay) '("PROP-AR" "PROP-RW"))) lp))
  )

  ;; rows: Area Required = prop rows (pad together, one per road width); round once
  (setq arRows nil wsRows nil dtRows nil)
  (foreach p lp
    (if (cadr p)
      (setq arRows (ai:addto arRows (if (nth 8 p) (strcat (nth 2 p) " " (car p)) (car p)) (list (nth 3 p) (nth 4 p) (nth 5 p) (nth 6 p) (nth 7 p))))
      (setq wsRows (append wsRows (list (list (car p) (ai:r3 (nth 3 p)) (ai:r3 (nth 4 p)) (ai:r3 (nth 5 p)) (ai:r3 (nth 6 p))))))
    )
  )
  (setq arRows (mapcar '(lambda (x) (list (car x) (ai:r3 (nth 1 x)) (ai:r3 (nth 2 x)) (ai:r3 (nth 3 x)) (ai:r3 (nth 4 x)) (nth 5 x))) arRows))
  (setq arRows (vl-sort arRows '(lambda (a b) (if (= (wcmatch (car a) "*Site") (wcmatch (car b) "*Site")) (< (car a) (car b)) (wcmatch (car a) "*Site")))))
  ;; Disposition / Timber rows: prop rows by type (widths added up), workspaces by type; sums of rounded values
  (foreach x arRows
    (setq rType (cond ((wcmatch (car x) "*Access Road") "Access Road") ((wcmatch (car x) "*Right-of-Way") "Right-of-Way") (T (car x))))
    (setq dtRows (ai:addto dtRows rType (list (nth 1 x) (nth 2 x) (nth 3 x) (nth 4 x)))))
  (foreach x wsRows (setq dtRows (ai:addto dtRows (car x) (cdr x))))
  (setq dtRows (mapcar '(lambda (x) (cons (car x) (mapcar 'ai:r3 (cdr x)))) dtRows))
  (if (null lp) (setq notes (cons "No closed polylines on Prop-WS / Prop-AR / Prop-RW / Prop-Riser / Workspace layers." notes)))

  ;; ---------- print ----------
  (ai:out "")
  (ai:out (strcat "AREAINFO  (CSF " (rtos csf 2 6) ", read only)"))
  (ai:out "")
  (ai:out "1. LAYERS WITH POLYLINES                        closed        ha   open")
  (foreach x (vl-sort inv '(lambda (a b) (< (strcase (car a)) (strcase (car b)))))
    (if (or (> (nth 1 x) 0) (ai:areaLayer-p (car x)))
      (ai:out (strcat "   " (ai:padr (car x) 44) (ai:padl (itoa (nth 1 x)) 6) (ai:padl (rtos (nth 2 x) 2 3) 10)
                      (ai:padl (if (> (nth 3 x) 0) (itoa (nth 3 x)) "") 7)))))
  (foreach l (list ai:DispLayer ai:CutLayer ai:WetLayer)
    (if (not (assoc l inv)) (ai:out (strcat "   " (ai:padr l 44) "  (none)"))))

  ;; Area Required
  (ai:out "")
  (ai:out "2. AREA REQUIRED                                Hectares    Acres  Length")
  (setq tH 0.0 tA 0.0 tL 0.0)
  (defun arLine (nm h a l) (setq tH (+ tH h) tA (+ tA a)) (ai:out (strcat "   " (ai:padr nm 42) (ai:h h) (ai:a a) (ai:padl l 8))))
  (foreach x arRows
    (if (and (= (car x) "Pad Site") (> (nth 2 x) 0.0) (< (nth 2 x) (nth 1 x)))
      (progn (arLine "Pad Site (Existing)" (nth 2 x) (ai:ac (nth 2 x)) "-")                       ; B17: the rest is subtracted, ha and acres
             (arLine "Pad Site (Extension)" (ai:r3 (- (nth 1 x) (nth 2 x))) (ai:r2 (- (ai:ac (nth 1 x)) (ai:ac (nth 2 x)))) "-"))
      (progn
        (setq len (if (wcmatch (car x) "*Access Road,*Right-of-Way") (fix (+ (nth 5 x) 0.999999)) nil))
        (if len (setq tL (+ tL len)))
        (arLine (car x) (nth 1 x) (ai:ac (nth 1 x)) (if len (itoa len) "-"))
      )
    )
  )
  (setq arTotal (ai:r3 tH))
  (ai:out (strcat "   " (ai:padr "Total" 42) (ai:h tH) (ai:a (ai:r2 tA)) (ai:padl (if (> tL 0) (itoa (fix tL)) "-") 8)))

  ;; Disposition and Timber: col = 2 (W) or 3 (C) in dtRows (name A W C Wt)
  (foreach tb (list (list "3. DISPOSITION AREAS (APPROXIMATE)" "Outside Existing" "Within Existing" 2)
                    (list "4. TIMBER SALVAGE (APPROXIMATE)" "New Cut" "Existing Cut" 3))
    (ai:out "")
    (ai:out (car tb))
    (ai:out (strcat "   " (ai:padr "" 26) (ai:padr (cadr tb) 19) (caddr tb)))
    (ai:out (strcat "   " (ai:padr "" 26) " Hectares    Acres   Hectares    Acres"))
    (setq x 0.0 y 0.0 tA 0.0 tL 0.0)
    (foreach rw dtRows
      (setq w (nth (nth 3 tb) rw) n (ai:r3 (- (nth 1 rw) w)) a (ai:r2 (- (ai:ac (nth 1 rw)) (ai:ac w)))   ; B17
            x (+ x n) tA (+ tA a) y (+ y w) tL (+ tL (ai:ac w)))
      (ai:out (strcat "   " (ai:padr (car rw) 26) (ai:h n) (ai:a a) "  " (ai:h w) (ai:a (ai:ac w)))))
    (ai:out (strcat "   " (ai:padr "Total" 26) (ai:h x) (ai:a (ai:r2 tA)) "  " (ai:h y) (ai:a (ai:r2 tL))))
  )

  ;; Upland / Wetland (B15: pad + roads; also shown with the workspaces)
  (setq wet 0.0)
  (foreach x arRows (setq wet (+ wet (nth 4 x))))
  (setq wet (ai:r3 wet) up (ai:r3 (- arTotal wet)))
  (ai:out "")
  (ai:out "5. AREA WITHIN UPLAND / WETLAND                 Hectares    Acres")
  (ai:out (strcat "   " (ai:padr "Upland" 42) (ai:h up) (ai:a (ai:r2 (- (ai:r2 tA) (ai:ac wet))))))   ; B17: total acres - wetland acres
  (ai:out (strcat "   " (ai:padr "Wetland" 42) (ai:h wet) (ai:a (ai:ac wet))))
  (ai:out (strcat "   " (ai:padr "Total" 42) (ai:h arTotal) (ai:a (ai:r2 tA))))
  (if wsRows
    (progn
      (setq x arTotal y wet)
      (foreach rw wsRows (setq x (+ x (nth 1 rw)) y (+ y (nth 4 rw))))
      (ai:out (strcat "   (with the workspaces: Upland " (rtos (ai:r3 (- x y)) 2 3) ", Wetland " (rtos (ai:r3 y) 2 3) ", Total " (rtos (ai:r3 x) 2 3) ")"))))

  ;; Incidental: each workspace on its own
  (ai:out "")
  (ai:out "6. INCIDENTAL ACTIVITIES                        Hectares")
  (setq n 0)
  (foreach rw wsRows (ai:out (strcat "   IA" (ai:padr (itoa (setq n (1+ n))) 3) (ai:padr (car rw) 39) (ai:h (nth 1 rw)))))
  (if (= n 0) (ai:out "   (no workspaces)"))

  (if cutFromBush (setq notes (cons "Existing Cut worked out from Topo-Bush (cleared = outside the closed bush line), because nothing is drawn on Areas Linework-Existing Cut." notes)))
  (if (and (assoc "Topo-Bush" inv) (> (nth 3 (assoc "Topo-Bush" inv)) 0))
    (setq notes (cons (strcat "Topo-Bush has " (itoa (nth 3 (assoc "Topo-Bush" inv))) " open polyline(s): only closed bush lines are used.") notes)))
  (ai:out "")
  (if notes
    (progn (ai:out "NOTES:") (foreach m (reverse notes) (ai:out (strcat "   - " m))))
    (ai:out "NOTES: none."))
  (ai:out (strcat "Drawing: " (getvar "DWGPREFIX") (getvar "DWGNAME")))
  (ai:out "Compare with the signed PDF.")

  (ai:cleanup)
  (ai:show)
  (princ)
)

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
