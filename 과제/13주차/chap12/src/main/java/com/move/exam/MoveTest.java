package com.move.exam;

import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;

@WebServlet("/")
public class MoveTest extends HttpServlet {
	private static final long serialVersionUID = 1L;

	public MoveTest() {
		super();
	}

	protected void doGet(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
		//													0123456789
		String uri = request.getRequestURI();			//	/ch12/a
		String conPath = request.getContextPath();		//	/ch12
		String com = uri.substring(conPath.length());	//	     /a

		String view = null;

		if (com.equals("/a") || com.equals("/")) {
			view = "a.jsp";

		} else if (com.equals("/b")) {
			view = "redirect:b.jsp";
		}

		if (view.startsWith("redirect:")) {
			response.sendRedirect("b.jsp");
		} else {
			request.getRequestDispatcher(view).forward(request, response);
		}
	}

	protected void doPost(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
		doGet(request, response);
	}

}
