#pragma once
#include "input_controller.hpp"

namespace window
{
	class window_controller
	{
		window_controller();

		GLFWwindow* window;
		double fpsLastTime, fpsFrameCount;
		static graphics::camera camera;

		// Actual framebuffer size in pixels (differs from SCR_WIDTH/SCR_HEIGHT
		// on HiDPI displays and after the window is resized).
		int framebufferWidth = SCR_WIDTH;
		int framebufferHeight = SCR_HEIGHT;

		void handleInput();
		void applyFramebufferSize(int width, int height);

	public:
		input_controller inputController;
	
		static window_controller& getInstance();
		~window_controller();

		void fpsCounter();
		bool shouldClose() { return glfwWindowShouldClose(window); }
		void swapBuffers() { glfwSwapBuffers(window); }
		void pollEventsAndHandleInput() { fpsCounter(); glfwPollEvents(); /* HANDLE INPUT */ handleInput(); }

		graphics::camera& getCamera() { return camera; }

		static graphics::camera& getMainCamera() { return window_controller::getInstance().getCamera(); }
		// GLFW callback trampoline. GLFW invokes callbacks only from glfwPollEvents(),
		// i.e. after the singleton is fully constructed, so it may call getInstance().
		static void onFramebufferResize(GLFWwindow* window, int width, int height);
		int getFramebufferWidth() const { return framebufferWidth; }
		int getFramebufferHeight() const { return framebufferHeight; }

		void initImGui();
		void draw();

		glm::vec2 getMousePos() { return inputController.lastMousePos; }
	};
}
