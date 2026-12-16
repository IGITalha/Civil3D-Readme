;; CLLINES - investigation: what lines are on the centreline layer?
;; Lists every line / polyline / arc on "Areas Linework-Text and Centreline"
;; in model space: number, type, handle, length, start and end point, and how
;; much of it lies on top of (within 1 m of) another line on the same layer.
;; Then type a number to zoom to that line and select it (Ctrl+1 shows its
;; properties). Reads only. Changes nothing in the drawing.
;; Lengths are drawing lengths (not divided by the CSF).

(defun cl:xy (p) (strcat (rtos (car p) 2 1) "," (rtos (cadr p) 2 1)))

(defun cl:len (e) (vlax-curve-getDistAtParam e (vlax-curve-getEndParam e)))

;; Percent of line e that is within 1 m of any other line in lst
(defun cl:alongside (e lst / len st d p hit tot q)
  (setq len (cl:len e)
        st  (max 2.0 (/ len 500.0))
        d 0.0 hit 0 tot 0)
  (while (<= d len)
    (setq p (vlax-curve-getPointAtDist e d) tot (1+ tot))
    (if (and p
             (vl-some
               '(lambda (o)
                  (and (not (eq o e))
                       (setq q (vlax-curve-getClosestPointTo o p))
                       (< (distance p q) 1.0)))
               lst))
      (setq hit (1+ hit)))
    (setq d (+ d st)))
  (if (> tot 0) (fix (+ 0.5 (* 100.0 (/ hit (float tot))))) 0))

(defun c:CLLINES (/ lay ss i lst n e d len pct ans p1 p2 dx dy m)
  (vl-load-com)
  (setq lay "Areas Linework-Text and Centreline")
  (setq ss (ssget "X" (list '(0 . "LINE,LWPOLYLINE,POLYLINE,ARC,SPLINE")
                            (cons 8 lay) '(410 . "Model"))))
  (if (not ss)
    (princ (strcat "\nNo lines on " lay " in model space."))
    (progn
      (setq i 0 lst nil)
      (repeat (sslength ss)
        (setq lst (cons (ssname ss i) lst) i (1+ i)))
      (setq lst (reverse lst))
      (princ (strcat "\n" (itoa (length lst)) " line(s) on " lay ":"))
      (setq n 0)
      (foreach e lst
        (setq n   (1+ n)
              d   (entget e)
              len (cl:len e)
              pct (cl:alongside e lst))
        (princ (strcat "\n " (itoa n) ". " (cdr (assoc 0 d))
                       "  handle " (cdr (assoc 5 d))
                       "  length " (rtos len 2 1) " m"
                       "  from " (cl:xy (vlax-curve-getStartPoint e))
                       "  to " (cl:xy (vlax-curve-getEndPoint e))
                       (if (> pct 0)
                         (strcat "  << " (itoa pct) "% lies on top of another line")
                         ""))))
      (if (/= (getvar "CTAB") "Model")
        (princ "\nGo to the Model tab and run CLLINES again to zoom to a line.")
        (while (setq ans (progn (initget 4)
                                (getint (strcat "\nNumber to zoom to (1-" (itoa (length lst))
                                                ") <Enter to finish>: "))))
          (if (and (> ans 0) (<= ans (length lst)))
            (progn
              (setq e  (nth (1- ans) lst)
                    p1 (vlax-curve-getStartPoint e)
                    p2 (vlax-curve-getEndPoint e))
              ;; window around the whole line, plus a margin
              (vla-GetBoundingBox (vlax-ename->vla-object e) 'p1 'p2)
              (setq p1 (vlax-safearray->list p1)
                    p2 (vlax-safearray->list p2)
                    dx (- (car p2) (car p1))
                    dy (- (cadr p2) (cadr p1))
                    m  (max 20.0 (* 0.3 (max dx dy))))
              (command "_.ZOOM" "_W"
                       (list (- (car p1) m) (- (cadr p1) m))
                       (list (+ (car p2) m) (+ (cadr p2) m)))
              (sssetfirst nil (ssadd e))
              (princ (strcat "\nLine " (itoa ans) " is selected. Ctrl+1 shows its properties.")))
            (princ "\nNo line with that number."))))))
  (princ))

(princ "\nCLLINES loaded. Type CLLINES.")
(princ)
